# frozen_string_literal: true

module Hashie
  #
  # Rash is a Hash whose keys can be Regexps, or Ranges, which will
  # match many input keys.
  #
  # A good use case for this class is routing URLs in a web framework.
  # The Rash's keys match URL patterns, and the values specify actions
  # which can handle the URL. When the Rash's value is proc, the proc
  # will be automatically called with the regexp's matched groups as
  # block arguments.
  #
  # Usage example:
  #
  #     greeting = Hashie::Rash.new( /^Mr./ => "Hello sir!", /^Mrs./ => "Evening, madame." )
  #     greeting["Mr. Steve Austin"] #=> "Hello sir!"
  #     greeting["Mrs. Steve Austin"] #=> "Evening, madame."
  #
  # Note: The Rash is automatically optimized every 500 accesses
  #       (Regexps get sorted by how often they get matched).
  #       If this is too low or too high, you can tune it by
  #       setting: `rash.optimize_every = n`
  #
  # @example Match strings and numbers using pattern keys
  #   rash = Hashie::Rash.new(/^Mr\./ => 'Hello sir!', (1..5) => 'small')
  #   rash['Mr. Austin'] # => 'Hello sir!'
  #   rash[3] # => 'small'
  class Rash
    # @example Configure the interval between regular-expression optimizations
    #   rash = Hashie::Rash.new
    #   rash.optimize_every # => 500
    #   rash.optimize_every = 10
    #   rash.optimize_every # => 10
    attr_accessor :optimize_every

    # @example Initialize literal, regular-expression, and range keys
    #   rash = Hashie::Rash.new('home' => 'index', /^user/ => 'profile', (1..5) => 'small')
    #   rash['home'] # => 'index'
    #   rash['user/1'] # => 'profile'
    #   rash[2] # => 'small'
    def initialize(initial = {})
      @hash           = {}
      @regexes        = []
      @ranges         = []
      @regex_counts   = Hash.new(0)
      @optimize_every = 500
      @lookups        = 0

      update(initial)
    end

    # @example Add patterns and overwrite existing literal keys
    #   rash = Hashie::Rash.new('home' => 'old')
    #   rash.update('home' => 'index', /^user/ => 'profile')
    #   rash['home'] # => 'index'
    #   rash['user/1'] # => 'profile'
    def update(other)
      other.each do |key, value|
        self[key] = value
      end

      self
    end

    # @example Assign a pattern with a callable value
    #   rash = Hashie::Rash.new
    #   rash[/^hello (.+)$/] = ->(match) { "Hello, #{match[1]}!" }
    #   rash['hello Ada'] # => 'Hello, Ada!'
    def []=(key, value)
      case key
      when Regexp
        # key = normalize_regex(key)  # this used to just do: /#{regexp}/
        @regexes << key
      when Range
        @ranges << key
      end
      @hash[key] = value
    end

    #
    # Return the first thing that matches the key.
    #
    # @example Prefer literal matches and return nil for missing keys
    #   rash = Hashie::Rash.new(/^user/ => 'profile', 'user/admin' => 'admin')
    #   rash['user/admin'] # => 'admin'
    #   rash['user/1'] # => 'profile'
    #   rash['missing'] # => nil
    def [](key)
      all(key).first
    end

    #
    # Raise (or yield) unless something matches the key.
    #
    # @example Fetch a match or compute a fallback
    #   rash = Hashie::Rash.new(/^user/ => 'profile')
    #   rash.fetch('user/1') # => 'profile'
    #   rash.fetch('missing', 'fallback') # => 'fallback'
    #   rash.fetch('missing', nil) # => nil
    #   rash.fetch('missing') { |key| "unknown: #{key}" } # => 'unknown: missing'
    #
    # @example Raise for an unmatched key without a fallback
    #   error = begin
    #     Hashie::Rash.new.fetch('missing')
    #   rescue KeyError => exception
    #     exception
    #   end
    #   error.class # => KeyError
    #   error.message # => 'key not found: `"missing"`'
    def fetch(*args)
      raise ArgumentError, "expected 1-2 arguments, got `#{args.length}`" \
        unless (1..2).cover?(args.length)

      key, default = args

      all(key) do |value|
        return value
      end

      if block_given?
        yield key
      elsif args.length == 2
        default
      else
        raise KeyError, "key not found: `#{key.inspect}`"
      end
    end

    #
    # Return everything that matches the query.
    #
    # @example Enumerate all matching patterns
    #   rash = Hashie::Rash.new(/^user/ => 'profile', /admin$/ => 'admin')
    #   rash.all('user/admin').to_a # => ['profile', 'admin']
    #   values = []
    #   rash.all('user/admin') { |value| values << value }
    #   values # => ['profile', 'admin']
    def all(query)
      return to_enum(:all, query) unless block_given?

      if @hash.include? query
        yield @hash[query]
        return
      end

      case query
      when String
        _optimize_if_necessary!

        # see if any of the regexps match the string
        @regexes.each do |regex|
          match = regex.match(query)
          next unless match

          @regex_counts[regex] += 1
          value = @hash[regex]
          if value.respond_to? :call
            yield value.call(match)
          else
            yield value
          end
        end

      when Numeric
        # see if any of the ranges match the integer
        @ranges.each do |range|
          yield @hash[range] if range.cover? query
        end

      when Regexp
        # Reverse operation: `rash[/regexp/]` returns all string keys matching the regexp
        @hash.each do |key, val|
          yield val if key.is_a?(String) && query =~ key
        end
      end
    end

    # @example Delegate ordinary hash operations to stored entries
    #   rash = Hashie::Rash.new('home' => 'index')
    #   rash.keys # => ['home']
    #   rash.size # => 1
    def method_missing(method_name, ...)
      if @hash.respond_to?(method_name)
        @hash.public_send(method_name, ...)
      else
        super
      end
    end

    # @example Advertise delegated hash operations
    #   rash = Hashie::Rash.new
    #   rash.respond_to?(:keys) # => true
    #   rash.respond_to?(:unknown_operation) # => false
    def respond_to_missing?(method_name, _include_private = false)
      @hash.respond_to?(method_name)
    end

    private

    def _optimize_if_necessary!
      return unless (@lookups += 1) >= @optimize_every

      @regexes = @regexes.sort_by { |regex| -@regex_counts[regex] }
      @lookups = 0
    end
  end
end
