# frozen_string_literal: true

module Hashie
  module Extensions
    module Mash
      # Rejects assignments that would shadow existing Mash methods.
      #
      # @example
      #   klass = Class.new(Hashie::Mash) do
      #     include Hashie::Extensions::Mash::SafeAssignment
      #   end
      #   mash = klass.new
      #   expect { mash[:size] = 2 }.to raise_error(ArgumentError, /clashes/)
      #   mash.empty? # => true
      module SafeAssignment
        def custom_writer(key, *args) # :nodoc:
          _assignable_key(key)
          super
        end

        # @example
        #   klass = Class.new(Hashie::Mash) do
        #     include Hashie::Extensions::Mash::SafeAssignment
        #   end
        #   mash = klass.new
        #   mash[:name] = 'Ada'
        #   mash.name # => 'Ada'
        #   expect { mash[:size] = 2 }.to raise_error(ArgumentError, /clashes/)
        def []=(*args)
          custom_writer(*args)
        end

        private

        def _assignable_key(key)
          # Check the key as it will be stored, so extensions that change keys,
          # such as TransformKeys, cannot store a key that shadows a method.
          stored = super
          raise ArgumentError, "the property `#{stored}` clashes with an existing method" if !key?(stored) && respond_to?(stored, true)

          stored
        end
      end
    end
  end
end
