# frozen_string_literal: true

module Hashie
  module Extensions
    # MethodReader allows you to access keys of the hash
    # via method calls. This gives you an OStruct like way
    # to access your hash's keys. It will recognize keys
    # either as strings or symbols.
    #
    # Note that while nil keys will be returned as nil,
    # undefined keys will raise NoMethodErrors. Also note that
    # #respond_to? has been patched to appropriately recognize
    # key methods.
    #
    # @example
    #   class User < Hash
    #     include Hashie::Extensions::MethodReader
    #   end
    #
    #   user = User.new
    #   user['first_name'] = 'Michael'
    #   user.first_name # => 'Michael'
    #
    #   user[:last_name] = 'Bleigh'
    #   user.last_name # => 'Bleigh'
    #
    #   user[:birthday] = nil
    #   user.birthday # => nil
    #
    #   expect { user.not_declared }.to raise_error(NoMethodError)
    module MethodReader
      # @example Advertise readers for existing keys
      #   hash = { name: 'Ada' }.extend(Hashie::Extensions::MethodReader)
      #   hash.respond_to?(:name) # => true
      #   hash.respond_to?(:missing) # => false
      def respond_to_missing?(name, include_private = false)
        return true if key?(name) || key?(name.is_a?(Symbol) ? name.name : name.to_sym)

        super
      end

      # @example Read both symbol and string keys
      #   hash = { name: 'Ada', 'age' => 42 }.extend(Hashie::Extensions::MethodReader)
      #   hash.name # => 'Ada'
      #   hash.age # => 42
      def method_missing(name, *args)
        if key?(name)
          self[name]
        else
          sname = name.is_a?(Symbol) ? name.name : name.to_s
          if key?(sname)
            self[sname]
          elsif sname.end_with?('?')
            kname = sname[0..-2]
            key?(kname) || key?(kname.to_sym)
          else
            super
          end
        end
      end
    end

    # MethodWriter gives you #key_name= shortcuts for
    # writing to your hash. Keys are written as strings,
    # override #convert_key if you would like to have symbols
    # or something else.
    #
    # Note that MethodWriter also overrides #respond_to such
    # that any #method_name= will respond appropriately as true.
    #
    # @example
    #   class MyHash < Hash
    #     include Hashie::Extensions::MethodWriter
    #   end
    #
    #   h = MyHash.new
    #   h.awesome = 'sauce'
    #   h['awesome'] # => 'sauce'
    #
    module MethodWriter
      # @example Advertise arbitrary writers
      #   hash = {}.extend(Hashie::Extensions::MethodWriter)
      #   hash.respond_to?(:name=) # => true
      #   hash.respond_to?(:name) # => false
      def respond_to_missing?(name, include_private = false)
        return true if (name.is_a?(Symbol) ? name.name : name.to_s).end_with?('=')

        super
      end

      # @example Write string keys with assignment syntax
      #   hash = {}.extend(Hashie::Extensions::MethodWriter)
      #   hash.name = 'Ada'
      #   hash # => { 'name' => 'Ada' }
      def method_missing(name, *args)
        sname = name.is_a?(Symbol) ? name.name : name.to_s
        return self[convert_key(sname[0..-2])] = args.first if args.size == 1 && sname.end_with?('=')

        super
      end

      # @example Normalize a writer key
      #   hash = {}.extend(Hashie::Extensions::MethodWriter)
      #   hash.convert_key(:name) # => 'name'
      def convert_key(key)
        key.to_s
      end
    end

    # MethodQuery gives you the ability to check for the truthiness
    # of a key via method calls. Note that it will return false if
    # the key is set to a non-truthful value, not if the key isn't
    # set at all. Use #key? for checking if a key has been set.
    #
    # MethodQuery will check against both string and symbol names
    # of the method for existing keys. It also patches #respond_to
    # to appropriately detect the query methods.
    #
    # @example
    #   class MyHash < Hash
    #     include Hashie::Extensions::MethodQuery
    #   end
    #
    #   h = MyHash.new
    #   h['abc'] = 123
    #   h.abc? # => true
    #   h['def'] = nil
    #   h.def? # => false
    #   expect { h.hji? }.to raise_error(NoMethodError)
    module MethodQuery
      # @example Advertise queries for present keys, including nil values
      #   hash = { name: nil }.extend(Hashie::Extensions::MethodQuery)
      #   hash.respond_to?(:name?) # => true
      #   hash.respond_to?(:missing?) # => false
      def respond_to_missing?(name, include_private = false)
        if _query_method?(name) && _indifferent_key?(_key_from_query_method(name))
          true
        else
          super
        end
      end

      # @example Query the truthiness of values
      #   hash = { active: true, disabled: nil }.extend(Hashie::Extensions::MethodQuery)
      #   hash.active? # => true
      #   hash.disabled? # => false
      def method_missing(name, *args)
        return super unless args.empty?

        if _query_method?(name)
          key = _key_from_query_method(name)
          if _indifferent_key?(key)
            !!(self[key] || self[key.to_sym])
          else
            super
          end
        else
          super
        end
      end

      private

      def _indifferent_key?(name)
        name = name.to_s
        key?(name) || key?(name.to_sym)
      end

      def _key_from_query_method(query_method)
        (query_method.is_a?(Symbol) ? query_method.name : query_method.to_s)[0..-2]
      end

      def _query_method?(name)
        (name.is_a?(Symbol) ? name.name : name.to_s).end_with?('?')
      end
    end

    # A macro module that will automatically include MethodReader,
    # MethodWriter, and MethodQuery, giving you the ability to read,
    # write, and query keys in a hash using method call shortcuts.
    #
    # @example Read, write, and query through methods
    #   hash = {}.extend(Module.new { include Hashie::Extensions::MethodAccess })
    #   hash.name = 'Ada'
    #   hash.name # => 'Ada'
    #   hash.name? # => true
    module MethodAccess
      def self.included(base)
        [MethodReader, MethodWriter, MethodQuery].each do |mod|
          base.send :include, mod
        end
      end
    end

    # A module shared between MethodOverridingWriter and MethodOverridingInitializer
    # to contained shared logic. This module aids in redefining existing hash methods.
    #
    # @example Preserve an overridden method under a double-underscore alias
    #   require 'hashie/extensions/method_access'
    #   class OverridingHash < Hash
    #     include Hashie::Extensions::MethodOverridingWriter
    #   end
    #   hash = OverridingHash.new
    #   hash.size = 'large'
    #   hash.size # => 'large'
    #   hash.__size # => 1
    module RedefineMethod
      # A key may replace `class` or `singleton_methods` on the object.
      alias _class class
      alias _singleton_methods singleton_methods

      private :_class, :_singleton_methods

      private

      def _method?(name)
        # No method has a name that is not valid in its encoding.
        return false unless name.valid_encoding?

        # Without building the list of every method the object has.
        _class.method_defined?(name) || _singleton_methods.include?(name.to_sym)
      end

      def _redefine_method(method_name)
        eigenclass = class << self; self; end
        eigenclass.__send__(:alias_method, "__#{method_name}", method_name)
        eigenclass.__send__(:define_method, method_name, -> { self[method_name] })
      end
    end

    # MethodOverridingWriter gives you #key_name= shortcuts for
    # writing to your hash. It allows methods to be overridden by
    # #key_name= shortcuts and aliases those methods with two
    # leading underscores.
    #
    # Keys are written as strings. Override #convert_key if you
    # would like to have symbols or something else.
    #
    # Note that MethodOverridingWriter also overrides
    # #respond_to_missing? such that any #method_name= will respond
    # appropriately as true.
    #
    # @example
    #   require 'hashie/extensions/method_access'
    #   class MyHash < Hash
    #     include Hashie::Extensions::MethodOverridingWriter
    #   end
    #
    #   h = MyHash.new
    #   h.awesome = 'sauce'
    #   h['awesome'] # => 'sauce'
    #   h.zip = 'a-dee-doo-dah'
    #   h.zip # => 'a-dee-doo-dah'
    #   h.__zip # => [[['awesome', 'sauce']], [['zip', 'a-dee-doo-dah']]]
    #
    module MethodOverridingWriter
      include RedefineMethod

      # @example Normalize keys before storage
      #   require 'hashie/extensions/method_access'
      #   hash = {}.extend(Hashie::Extensions::MethodOverridingWriter)
      #   hash.convert_key(:size) # => 'size'
      def convert_key(key)
        key.to_s
      end

      # @example Override a Hash method and keep access to the original
      #   require 'hashie/extensions/method_access'
      #   hash = {}.extend(Hashie::Extensions::MethodOverridingWriter)
      #   hash.size = 'large'
      #   hash.size # => 'large'
      #   hash.__size # => 1
      def method_missing(name, *args)
        sname = name.is_a?(Symbol) ? name.name : name.to_s
        if args.size == 1 && sname.end_with?('=')
          key = sname[0..-2]
          _redefine_method(key) if _method?(key) && !_already_overridden?(key)
          return self[convert_key(key)] = args.first
        end

        super
      end

      # @example Advertise method-overriding writers
      #   require 'hashie/extensions/method_access'
      #   hash = {}.extend(Hashie::Extensions::MethodOverridingWriter)
      #   hash.respond_to?(:size=) # => true
      def respond_to_missing?(name, include_private = false)
        return true if (name.is_a?(Symbol) ? name.name : name.to_s).end_with?('=')

        super
      end

      private

      def _already_overridden?(name)
        _method?("__#{name}")
      end
    end

    # A macro module that will automatically include MethodReader,
    # MethodOverridingWriter, and MethodQuery, giving you the ability
    # to read, write, and query keys in a hash using method call
    # shortcuts that can override object methods. Any overridden
    # object method is automatically aliased with two leading
    # underscores.
    #
    # @example Initialize, read, write, and query a conflicting key
    #   class OverridingHash < Hash
    #     include Hashie::Extensions::MethodAccessWithOverride
    #   end
    #   hash = OverridingHash.new(size: 'large')
    #   hash.size # => 'large'
    #   hash.size = 'small'
    #   hash.size? # => true
    #   hash.__size # => 1
    module MethodAccessWithOverride
      def self.included(base)
        [MethodReader, MethodOverridingWriter,
         MethodQuery, MethodOverridingInitializer].each do |mod|
          base.send :include, mod
        end
      end
    end

    # MethodOverridingInitializer allows you to override default hash
    # methods when passing in values from an existing hash. The overridden
    # methods are aliased with two leading underscores.
    #
    # @example
    #   require 'hashie/extensions/method_access'
    #   class MyHash < Hash
    #     include Hashie::Extensions::MethodOverridingInitializer
    #   end
    #
    #   h = MyHash.new(zip: 'a-dee-doo-dah')
    #   h.zip # => 'a-dee-doo-dah'
    #   h.__zip # => [[['zip', 'a-dee-doo-dah']]]
    module MethodOverridingInitializer
      include RedefineMethod

      # @example Initialize conflicting keys and preserve a default
      #   require 'hashie/extensions/method_access'
      #   class OverridingHash < Hash
      #     include Hashie::Extensions::MethodOverridingInitializer
      #   end
      #   hash = OverridingHash.new({ size: 'large' }, false)
      #   hash.size # => 'large'
      #   hash.__size # => 1
      #   hash[:missing] # => false
      def initialize(hash = {}, default = nil, &block)
        raise ArgumentError, 'cannot specify both a default value and a default block' if default && block

        self.default = default unless default.nil?
        self.default_proc = block if block

        hash.each do |key, value|
          skey = key.to_s
          _redefine_method(skey) if _method?(skey)
          self[skey] = value
        end
      end
    end
  end
end
