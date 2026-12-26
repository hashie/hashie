# frozen_string_literal: true

module Hashie
  module Extensions
    module Dash
      # Allows string and symbol access to declared Dash properties.
      #
      # @example
      #   klass = Class.new(Hashie::Dash) do
      #     include Hashie::Extensions::Dash::IndifferentAccess
      #     property :name
      #   end
      #   klass.new(name: 'Ada')['name'] # => 'Ada'
      module IndifferentAccess
        # @example Include indifferent access in a Dash subclass
        #   klass = Class.new(Hashie::Dash) do
        #     include Hashie::Extensions::Dash::IndifferentAccess
        #     property :name
        #   end
        #   klass.property?('name') # => true
        def self.included(base)
          base.extend ClassMethods
          base.send :include, Hashie::Extensions::IndifferentAccess
        end

        # @example Add Dash-specific class and instance methods when needed
        #   klass = Class.new(Hashie::Dash) { property :name }
        #   Hashie::Extensions::Dash::IndifferentAccess.maybe_extend(klass)
        #   klass.property?('name') # => true
        #   klass.include?(Hashie::Extensions::Dash::IndifferentAccess::InstanceMethods) # => true
        #   klass.singleton_class.included_modules.include?(Hashie::Extensions::Dash::IndifferentAccess::ClassMethods) # => true
        def self.maybe_extend(base)
          return unless _requires_extension?(base)

          base.extend(ClassMethods)
          base.send(:include, InstanceMethods)
        end

        def self._requires_extension?(klass)
          klass <= Hashie::Dash &&
            !klass.singleton_class.included_modules.include?(ClassMethods)
        end
        private_class_method :_requires_extension?

        # Instance methods for a Dash with indifferent access. A Dash that
        # includes only Hashie::Extensions::IndifferentAccess gets them too.
        #
        # @example
        #   klass = Class.new(Hashie::Dash) do
        #     include Hashie::Extensions::IndifferentAccess
        #     property :name
        #   end
        #   klass.include?(Hashie::Extensions::Dash::IndifferentAccess::InstanceMethods) # => true
        module InstanceMethods
          # @example Include defaults under string keys in the returned hash
          #   klass = Class.new(Hashie::Dash) do
          #     include Hashie::Extensions::Dash::IndifferentAccess
          #     property :name, default: 'Ada'
          #     property :age
          #   end
          #   klass.new(age: 37).to_h # => {'name' => 'Ada', 'age' => 37}
          def to_h
            super.to_h { |key, value| [Hashie::Extensions::IndifferentAccess.convert_key(key), value] }
          end
        end
        include InstanceMethods

        # @example
        #   klass = Class.new(Hashie::Dash) do
        #     include Hashie::Extensions::Dash::IndifferentAccess
        #     property :name, default: 'Ada'
        #   end
        #   klass.new.to_hash # => {'name' => 'Ada'}
        alias to_hash to_h

        # Class-level property and translation lookup with indifferent keys.
        #
        # @example
        #   klass = Class.new(Hashie::Dash) do
        #     include Hashie::Extensions::Dash::IndifferentAccess
        #     property :name
        #   end
        #   klass.property?('name') # => true
        module ClassMethods
          # Check to see if the specified property has already been
          # defined.
          #
          # @example
          #   klass = Class.new(Hashie::Dash) do
          #     include Hashie::Extensions::Dash::IndifferentAccess
          #     property :name
          #   end
          #   klass.property?('name') # => true
          #   klass.property?(:missing) # => false
          def property?(name)
            targets = if _translation_for?(name)
                        Array(translations.find { |key, _| key.to_s == name.to_s }.last)
                      else
                        [name]
                      end
            targets.all? do |target|
              properties.any? { |property| property.to_s == target.to_s }
            end
          end

          # Check to see if the specified property is
          # required. Accepts a string or a symbol.
          #
          # @example
          #   klass = Class.new(Hashie::Dash) do
          #     include Hashie::Extensions::Dash::IndifferentAccess
          #     property :name, required: true
          #     property :age
          #   end
          #   klass.required?('name') # => true
          #   klass.required?(:name) # => true
          #   klass.required?('age') # => false
          def required?(name)
            super || required_properties.any? { |key, _| key.to_s == name.to_s }
          end

          # @example Look up a translation with a string or symbol
          #   klass = Class.new(Hashie::Dash) do
          #     include Hashie::Extensions::Dash::PropertyTranslation
          #     include Hashie::Extensions::Dash::IndifferentAccess
          #     property :name, from: :fullName
          #   end
          #   klass.translation_exists?('fullName') # => true
          #   klass.translation_exists?(:missing) # => false
          def translation_exists?(name)
            name = name.to_s
            !!translations.keys.find { |key| key.to_s == name }
          end

          # @example Apply a transformer declared with a symbol key
          #   klass = Class.new(Hashie::Dash) do
          #     include Hashie::Extensions::Dash::PropertyTranslation
          #     include Hashie::Extensions::Dash::IndifferentAccess
          #     property :age, transform_with: ->(value) { value.to_i }
          #   end
          #   klass.transformed_property('age', '37') # => 37
          def transformed_property(property_name, value)
            transform = transforms[property_name] || transforms[property_name.to_sym]
            transform.call(value)
          end

          # @example Find a transformer regardless of key type
          #   klass = Class.new(Hashie::Dash) do
          #     include Hashie::Extensions::Dash::PropertyTranslation
          #     include Hashie::Extensions::Dash::IndifferentAccess
          #     property :age, transform_with: ->(value) { value.to_i }
          #   end
          #   klass.transformation_exists?('age') # => true
          #   klass.transformation_exists?(:missing) # => false
          def transformation_exists?(name)
            name = name.to_s
            !!transforms.keys.find { |key| key.to_s == name }
          end

          private

          def _translation_for?(name)
            included_modules.include?(Hashie::Extensions::Dash::PropertyTranslation) &&
              translation_exists?(name)
          end
        end
      end
    end
  end
end
