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
            result = {}
            super.each_pair { |key, value| result[Hashie::Extensions::IndifferentAccess.convert_key(key)] = value }
            result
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
            # PropertyTranslation answers for the name as given when it is included last.
            targets = _indifferent_translations[_indifferent_name(name)] if translation_exists?(name)
            return _indifferent_properties.include?(_indifferent_name(name)) unless targets

            targets.all? { |target| _indifferent_properties.include?(target) }
          end

          # Defines a property, and forgets the names it kept.
          #
          # @example
          #   klass = Class.new(Hashie::Dash) do
          #     include Hashie::Extensions::Dash::IndifferentAccess
          #   end
          #   klass.property?('name') # => false
          #   klass.property :name
          #   klass.property?('name') # => true
          def property(property_name, options = {})
            super
          ensure
            @_indifferent_names = nil unless frozen?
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
            _indifferent_names[:required].include?(_indifferent_name(name))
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
            _indifferent_translations.key?(_indifferent_name(name))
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
            _indifferent_names[:transforms].include?(_indifferent_name(name))
          end

          private

          def _translating?
            include?(Hashie::Extensions::Dash::PropertyTranslation)
          end

          def _indifferent_name(name)
            name.is_a?(Symbol) ? name.name : name.to_s
          end

          def _indifferent_properties
            _indifferent_names[:properties]
          end

          def _indifferent_translations
            _indifferent_names[:translations]
          end

          # The names as Strings, kept until a property is defined. A frozen
          # class cannot keep them.
          def _indifferent_names
            return @_indifferent_names if @_indifferent_names

            names = _build_indifferent_names
            @_indifferent_names = names unless frozen?
            names
          end

          def _build_indifferent_names
            translating = _translating?
            {
              properties: _indifferent_set(properties),
              required: _indifferent_set(required_properties.keys),
              transforms: _indifferent_set(translating ? transforms.keys : []),
              # The properties that each translated name writes to.
              translations: (translating ? translations_hash : {}).to_h do |from, targets|
                [_indifferent_name(from), targets.keys.map { |target| _indifferent_name(target) }]
              end
            }.freeze
          end

          def _indifferent_set(names)
            names.to_set { |name| _indifferent_name(name) }.freeze
          end
        end
      end
    end
  end
end
