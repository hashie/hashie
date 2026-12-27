# frozen_string_literal: true

module Hashie
  module Extensions
    # @example Locate the hash containing a key
    #   Hashie::Extensions::DeepLocate.deep_locate(:name, { user: { name: 'Ada' } }) # => [{ name: 'Ada' }]
    module DeepLocate
      # The module level implementation of #deep_locate, in case you do not want
      # to include/extend the base data structure. For further examples please
      # see #deep_locate.
      #
      # @example
      #   books = [{ title: 'Ruby for beginners', pages: 120 }, { pages: 80 }]
      #   comparator = ->(key, _value, _object) { key == :title }
      #   Hashie::Extensions::DeepLocate.deep_locate(comparator, books) # => [{ title: 'Ruby for beginners', pages: 120 }]
      def self.deep_locate(comparator, object)
        comparator = _construct_key_comparator(comparator, object) unless comparator.respond_to?(:call)

        _deep_locate(comparator, object)
      # A container that contains itself would be searched forever. Rescuing
      # the overflow keeps the search free of any per-container tracking.
      rescue *STACK_OVERFLOW_ERRORS
        raise ArgumentError, 'stack level too deep searching nested data, which may contain itself'
      end

      # The first Enumerable that #deep_locate would return, or nil. The
      # search stops there.
      #
      # @api private
      # @example
      #   books = [{ title: 'Ruby for beginners' }, { title: 'CSS for intermediates' }]
      #   Hashie::Extensions::DeepLocate._deep_locate_first(:title, books) # => { title: 'Ruby for beginners' }
      #   Hashie::Extensions::DeepLocate._deep_locate_first(:pages, books) # => nil
      def self._deep_locate_first(comparator, object)
        comparator = _construct_key_comparator(comparator, object) unless comparator.respond_to?(:call)

        _deep_locate_first_in(comparator, object)
      rescue *STACK_OVERFLOW_ERRORS
        raise ArgumentError, 'stack level too deep searching nested data, which may contain itself'
      end

      # Performs a depth-first search on deeply nested data structures for a
      # given comparator callable and returns each Enumerable, for which the
      # callable returns true for at least one the its elements.
      #
      # The comparator must not add or remove elements of the collections that
      # are searched. The result of such a search is not defined.
      #
      # A stream, which is an Enumerable that responds to +pos+ and +rewind+
      # such as a File, is not searched and is not read.
      #
      # @example
      #   books = [
      #     {
      #       title: "Ruby for beginners",
      #       pages: 120
      #     },
      #     {
      #       title: "CSS for intermediates",
      #       pages: 80
      #     },
      #     {
      #       title: "Collection of ruby books",
      #       books: [
      #         {
      #           title: "Ruby for the rest of us",
      #           pages: 576
      #         }
      #       ]
      #     }
      #   ]
      #
      #   books.extend(Hashie::Extensions::DeepLocate)
      #
      #   ruby_titles = ->(key, value, _object) { key == :title && value.include?("Ruby") }
      #   books.deep_locate(ruby_titles) # => [{ title: 'Ruby for beginners', pages: 120 }, { title: 'Ruby for the rest of us', pages: 576 }]
      #   short_books = ->(key, value, _object) { key == :pages && value <= 120 }
      #   books.deep_locate(short_books) # => [{ title: 'Ruby for beginners', pages: 120 }, { title: 'CSS for intermediates', pages: 80 }]
      def deep_locate(comparator)
        Hashie::Extensions::DeepLocate.deep_locate(comparator, self)
      end

      def self._construct_key_comparator(search_key, object)
        if (object.respond_to?(:indifferent_access?) && object.indifferent_access?) ||
           _activesupport_indifferent?(object)
          search_key = search_key.to_s
        end

        lambda do |non_callable_object|
          ->(key, _, _) { key == non_callable_object }
        end.call(search_key)
      end
      private_class_method :_construct_key_comparator

      def self._deep_locate(comparator, object, result = [])
        if object.is_a?(::Enumerable)
          if object.is_a?(::Hash)
            # Two block parameters let Hash#any? yield without a pair array.
            result.push object if object.any? { |key, value| comparator.call(key, value, object) }
            object.each_value { |value| _deep_locate(comparator, value, result) if value.is_a?(::Enumerable) }
          elsif object.is_a?(::Array)
            result.push object if object.any? { |value| comparator.call(nil, value, object) }
            # An Array is walked in place, not copied with entries.
            object.each { |value| _deep_locate(comparator, value, result) if value.is_a?(::Enumerable) }
          elsif _stream?(object)
            # A stream, such as a File, has a read position that each moves.
            # It is a value for the comparator, but it is not searched.
          else
            result.push object if object.any? { |value| comparator.call(nil, value, object) }
            children = object.respond_to?(:values) ? object.values : object.entries
            children.each { |value| _deep_locate(comparator, value, result) if value.is_a?(::Enumerable) }
          end
        end

        result
      end
      private_class_method :_deep_locate

      # Searches in the order of _deep_locate. It keeps no list of matches
      # and leaves no block early, so that it allocates nothing.
      def self._deep_locate_first_in(comparator, object)
        return unless object.is_a?(::Enumerable)

        found = nil
        if object.is_a?(::Hash)
          return object if object.any? { |key, value| comparator.call(key, value, object) }

          object.any? { |_key, value| found = _deep_locate_first_in(comparator, value) }
        elsif object.is_a?(::Array)
          return object if object.any? { |value| comparator.call(nil, value, object) }

          object.any? { |value| found = _deep_locate_first_in(comparator, value) }
        elsif !_stream?(object)
          return object if object.any? { |value| comparator.call(nil, value, object) }

          children = object.respond_to?(:values) ? object.values : object.entries
          children.any? { |value| found = _deep_locate_first_in(comparator, value) }
        end
        found
      end
      private_class_method :_deep_locate_first_in

      def self._stream?(object)
        object.respond_to?(:rewind) && object.respond_to?(:pos)
      end
      private_class_method :_stream?

      def self._activesupport_indifferent?(object)
        defined?(::ActiveSupport::HashWithIndifferentAccess) &&
          object.is_a?(::ActiveSupport::HashWithIndifferentAccess)
      end
      private_class_method :_activesupport_indifferent?
    end
  end
end
