# frozen_string_literal: true

require 'spec_helper'

Hashie::Hash.class_eval do
  def self.inherited(klass)
    klass.instance_variable_set('@inheritance_test', true)
  end
end

class DashTest < Hashie::Dash
  property :first_name, required: true
  property :email
  property :count, default: 0
end

class DashTestDefaultProc < Hashie::Dash
  property :fields, default: -> { [] }
end

class DashNoRequiredTest < Hashie::Dash
  property :first_name
  property :email
  property :count, default: 0
end

class DashWithCoercion < Hashie::Dash
  include Hashie::Extensions::Coercion

  property :person
  property :city

  coerce_key :person, ::DashNoRequiredTest
end

class PropertyBangTest < Hashie::Dash
  property :important!
end

class SubclassedTest < DashTest
  property :last_name, required: true
end

class RequiredMessageTest < DashTest
  property :first_name, required: true, message: 'must be set'
end

class DashDefaultTest < Hashie::Dash
  property :aliases, default: ['Snake']
end

class DeferredTest < Hashie::Dash
  property :created_at, default: proc { Time.now }
end

class DeferredWithSelfTest < Hashie::Dash
  property :created_at, default: -> { Time.now }
  property :updated_at, default: ->(test) { test.created_at }
end

describe DashTestDefaultProc do
  it 'to_json behaves correctly with default proc' do
    object = described_class.new
    expect(object.to_json).to eq '{"fields":[]}'
  end
end

describe DashTest do
  def property_required_error(property)
    [ArgumentError, "the property `#{property}` is required for `#{subject.class.name}`"]
  end

  def property_required_custom_error(property)
    [ArgumentError, "the property `#{property}` must be set"]
  end

  def property_message_without_required_error
    [ArgumentError, 'the :message option should be used with :required option']
  end

  def no_property_error(property)
    [NoMethodError, "the property `#{property}` is not defined for `#{subject.class.name}`"]
  end

  subject { described_class.new(first_name: 'Bob', email: 'bob@example.com') }

  let(:required_message) { RequiredMessageTest.new(first_name: 'Bob') }

  it('subclasses Hashie::Hash') { is_expected.to respond_to(:to_mash) }

  describe '#to_s' do
    subject { super().to_s }

    it { is_expected.to eq '#<DashTest count=0 email="bob@example.com" first_name="Bob">' }
  end

  it 'lists all set properties in inspect' do
    subject.first_name = 'Bob'
    subject.email = 'bob@example.com'
    expect(subject.inspect).to eq '#<DashTest count=0 email="bob@example.com" first_name="Bob">'
  end

  describe '[:count]' do
    subject { super()[:count] }

    it { is_expected.to be_zero }
  end

  it { is_expected.to respond_to(:first_name) }
  it { is_expected.to respond_to(:first_name=) }
  it { is_expected.not_to respond_to(:nonexistent) }

  it 'errors out for a non-existent property' do
    expect { subject['nonexistent'] }.to raise_error(*no_property_error('nonexistent'))
  end

  it 'errors out when attempting to set a required property to nil' do
    expect { subject.first_name = nil }.to raise_error(*property_required_error('first_name'))
  end

  it 'errors out when message added to not required property' do
    expect do
      class DashMessageOptionWithoutRequiredTest < Hashie::Dash
        property :first_name, message: 'is required.'
      end
    end.to raise_error(*property_message_without_required_error)

    expect do
      class DashMessageOptionWithoutRequiredTest < Hashie::Dash
        property :first_name, required: false, message: 'is required.'
      end
    end.to raise_error(*property_message_without_required_error)
  end

  context 'writing to properties' do
    it 'fails writing a required property to nil' do
      expect { subject.first_name = nil }.to raise_error(*property_required_error('first_name'))
      expect { required_message.first_name = nil }
        .to raise_error(*property_required_custom_error('first_name'))
    end

    it 'fails writing a required property to nil using []=' do
      expect { subject[:first_name] = nil }.to raise_error(*property_required_error('first_name'))
      expect { required_message[:first_name] = nil }
        .to raise_error(*property_required_custom_error('first_name'))
    end

    it 'fails writing to a non-existent property using []=' do
      expect { subject['nonexistent'] = 123 }.to raise_error(*no_property_error('nonexistent'))
    end

    it 'works for an existing property using []=' do
      subject[:first_name] = 'Bob'
      expect(subject[:first_name]).to eq 'Bob'
      expect { subject['first_name'] }.to raise_error(*no_property_error('first_name'))
    end

    it 'works for an existing property using a method call' do
      subject.first_name = 'Franklin'
      expect(subject.first_name).to eq 'Franklin'
    end
  end

  context 'reading from properties' do
    it 'fails reading from a non-existent property using []' do
      expect { subject['nonexistent'] }.to raise_error(*no_property_error('nonexistent'))
    end

    it 'is able to retrieve properties through blocks' do
      subject[:first_name] = 'Aiden'
      value = nil
      subject.[](:first_name) { |v| value = v }
      expect(value).to eq 'Aiden'
    end

    it 'is able to retrieve properties through blocks with method calls' do
      subject[:first_name] = 'Frodo'
      value = nil
      subject.first_name { |v| value = v }
      expect(value).to eq 'Frodo'
    end

    it 'evaluates a Proc value stored directly on a property when read' do
      subject[:first_name] = proc { 'Zorro' }
      expect(subject[:first_name]).to eq 'Zorro'
    end
  end

  context 'reading from deferred properties' do
    it 'evaluates proc after initial read' do
      expect(DeferredTest.new[:created_at]).to be_instance_of(Time)
    end

    it 'does not evaluate proc after subsequent reads' do
      deferred = DeferredTest.new
      created_at = deferred[:created_at]
      expect(deferred[:created_at]).to equal(created_at)
    end
  end

  context 'reading from a deferred property based on context' do
    it 'provides the current hash as context for evaluation' do
      deferred = DeferredWithSelfTest.new
      created_at = deferred[:created_at]
      expect(deferred[:created_at]).to equal(created_at)
      expect(deferred[:updated_at]).to equal(created_at)
    end
  end

  context 'converting from a Mash' do
    class ConvertingFromMash < Hashie::Dash
      property :property, required: true
    end

    context 'with property names that collide with methods' do
      it 'allows ordinary property names formerly occupied by validation and serialization helpers' do
        klass = Class.new(Hashie::Dash) do
          property :assert_property_exists!
          property :update_attributes
          property :flexibly_convert_to_hash
          property :name, required: true
        end
        dash = klass.new(
          name: 'Ada', assert_property_exists!: 'validation data',
          update_attributes: 'update data', flexibly_convert_to_hash: 'serialization data'
        )
        expect(dash.assert_property_exists!).to eq('validation data')
        expect(dash.update_attributes).to eq('update data')
        expect(dash.flexibly_convert_to_hash).to eq('serialization data')
        expect(dash.to_hash[:name]).to eq('Ada')
        expect { dash.name = nil }.to raise_error(ArgumentError, /the property `name`/)
      end

      it 'keeps Hash methods and validation helpers intact while allowing bracket access' do
        klass = Class.new(Hashie::Dash) do
          property :class, required: true
          property :keys
          property :to_h
          property :initialize
          property :_required?
          property :_assert_property_exists!
          property :_regular_reader
        end
        attributes = {
          class: 'parameter', keys: 'data', to_h: 'data', initialize: 'data',
          _required?: 'data', _assert_property_exists!: 'data', _regular_reader: 'data'
        }
        dash = klass.new(attributes)
        expect(dash.class).to equal(klass)
        expect(dash.keys).to match_array(attributes.keys)
        expect(dash.to_h).to eq(attributes)
        attributes.each { |key, value| expect(dash[key]).to eq(value) }
        expect { klass.new }.to raise_error(ArgumentError, /the property `class`/)
        expect { dash[:class] = nil }.to raise_error(ArgumentError, /the property `class`/)
        expect(klass.private_method_defined?(:_assert_property_exists!)).to be(true)
      end

      it 'does not replace custom readers or private writers' do
        klass = Class.new(Hashie::Dash) do
          def name
            self[:name].upcase
          end

          private

          def name=(_value)
            raise 'custom private writer'
          end

          property :name, required: true
        end
        dash = klass.new(name: 'Ada')
        expect(dash.name).to eq('ADA')
        expect(dash[:name]).to eq('Ada')
        expect { dash.name = 'Grace' }.to raise_error(NoMethodError, /private method/)
      end

      it 'uses bracket-only properties in conditional requirements' do
        klass = Class.new(Hashie::Dash) do
          property :class
          property :name, required: :class
        end
        expect(klass.new(class: false)[:name]).to be_nil
        expect { klass.new(class: true) }.to raise_error(ArgumentError, /the property `name`/)
      end

      it 'protects Trash translation helpers and translates into bracket-only properties' do
        klass = Class.new(Hashie::Trash) do
          property :class, from: :type, required: true
          property :_translations
        end
        dash = klass.new(type: 'parameter', _translations: 'data')
        expect(dash[:class]).to eq('parameter')
        expect(dash[:_translations]).to eq('data')
        expect(dash.class).to equal(klass)
        expect(klass.private_method_defined?(:_translations)).to be(true)
      end

      it 'does not replace Hash writers with translated source writers' do
        klass = Class.new(Hashie::Trash) do
          property :name, from: :default
        end
        dash = klass.new(default: 'Ada')
        expect(dash.name).to eq('Ada')
        dash.default = :missing
        expect(dash.default).to eq(:missing)
        expect(dash.name).to eq('Ada')
        dash[:default] = 'Grace'
        expect(dash.name).to eq('Grace')
      end
    end

    context 'with a property named required?' do
      let(:parameter_class) do
        Class.new(Hashie::Dash) do
          property :required?
          property :name, required: true
        end
      end

      it 'reports missing required values without calling the property getter as a validation helper' do
        expect { parameter_class.new(required?: true) }.to raise_error(ArgumentError, /the property `name`/)
        expect { parameter_class.new(name: nil, required?: false) }.to raise_error(ArgumentError, /the property `name`/)
      end

      it 'reads and writes the property without interfering with assignment validation' do
        parameter = parameter_class.new(name: 'limit', required?: false)
        expect(parameter.required?).to be(false)
        parameter[:required?] = true
        expect(parameter.required?).to be(true)
        expect { parameter.name = nil }.to raise_error(ArgumentError, /the property `name`/)
      end

      it 'supports a required declaration on the question-mark property itself' do
        klass = Class.new(Hashie::Dash) { property :required?, required: true }
        expect(klass.new(required?: false).required?).to be(false)
        expect { klass.new }.to raise_error(ArgumentError, /the property `required\?`/)
        expect { klass.new(required?: true)[:required?] = nil }.to raise_error(ArgumentError, /the property `required\?`/)
      end

      it 'preserves conditional requirements in subclasses' do
        klass = Class.new(parameter_class) { property :description, required: :required? }
        expect(klass.new(name: 'limit', required?: false).description).to be_nil
        expect { klass.new(name: 'limit', required?: true) }.to raise_error(ArgumentError, /the property `description`/)
      end

      it 'supports translated question-mark properties on Trash' do
        klass = Class.new(Hashie::Trash) do
          property :required?, from: :isRequired
          property :name, required: true
        end
        expect(klass.new(name: 'limit', isRequired: true).required?).to be(true)
        expect { klass.new(isRequired: true) }.to raise_error(ArgumentError, /the property `name`/)
      end
    end

    context 'with a property named required' do
      let(:parameter_class) do
        Class.new(Hashie::Dash) do
          property :name, required: true
          property :required, default: false
        end
      end

      it 'keeps the property value separate from required-property declarations' do
        parameter = parameter_class.new(name: 'limit', required: true)
        expect(parameter.required).to be(true)
        expect(parameter[:required]).to be(true)
        expect(parameter_class.required?(:name)).to be(true)
        expect(parameter_class.required?(:required)).to be(false)
        parameter.required = false
        expect(parameter.required).to be(false)
        expect { parameter.name = nil }.to raise_error(ArgumentError, /the property `name`/)
        expect { parameter_class.new(required: true) }.to raise_error(ArgumentError, /the property `name`/)
      end

      it 'supports a required declaration on the required property itself' do
        klass = Class.new(Hashie::Dash) { property :required, required: true }
        expect(klass.new(required: false).required).to be(false)
        expect(klass.new(required: true).required).to be(true)
        expect { klass.new }.to raise_error(ArgumentError, /the property `required`/)
        expect { klass.new(required: true).required = nil }.to raise_error(ArgumentError, /the property `required`/)
      end

      it 'preserves the property and validation in subclasses' do
        klass = Class.new(parameter_class)
        parameter = klass.new(name: 'limit')
        expect(parameter.required).to be(false)
        parameter.required = true
        expect(parameter.required).to be(true)
        expect { klass.new(required: false) }.to raise_error(ArgumentError, /the property `name`/)
      end

      it 'supports translated required properties on Trash' do
        klass = Class.new(Hashie::Trash) do
          property :name, required: true
          property :required, from: :isRequired, default: false
        end
        parameter = klass.new(name: 'limit', isRequired: true)
        expect(parameter.required).to be(true)
        parameter.required = false
        expect(parameter[:required]).to be(false)
        expect { klass.new(isRequired: true) }.to raise_error(ArgumentError, /the property `name`/)
      end
    end

    context 'without keeping the original keys' do
      let(:mash) { Hashie::Mash.new(property: 'test') }

      it 'does not pick up the property from the stringified key' do
        expect { ConvertingFromMash.new(mash) }.to raise_error(NoMethodError)
      end
    end

    context 'when keeping the original keys' do
      class KeepingMash < Hashie::Mash
        include Hashie::Extensions::Mash::KeepOriginalKeys
      end

      let(:mash) { KeepingMash.new(property: 'test') }

      it 'picks up the property from the original key' do
        expect { ConvertingFromMash.new(mash) }.not_to raise_error
      end
    end
  end

  describe '#new' do
    it 'fails with non-existent properties' do
      expect { described_class.new(bork: '') }.to raise_error(*no_property_error('bork'))
    end

    it 'sets properties that it is able to' do
      obj = described_class.new first_name: 'Michael'
      expect(obj.first_name).to eq 'Michael'
    end

    it 'accepts nil' do
      expect { DashNoRequiredTest.new(nil) }.not_to raise_error
    end

    it 'accepts block to define a global default' do
      obj = described_class.new { |_, key| key.to_s.upcase }
      expect(obj.first_name).to eq 'FIRST_NAME'
      expect(obj[:count]).to be_zero
    end

    it 'fails when required values are missing' do
      expect { described_class.new }.to raise_error(*property_required_error('first_name'))
    end

    it 'does not overwrite default values' do
      obj1 = DashDefaultTest.new
      obj1.aliases << 'El Rey'
      obj2 = DashDefaultTest.new
      expect(obj2.aliases).not_to include 'El Rey'
    end
  end

  describe '#merge' do
    it 'creates a new instance of the Dash' do
      new_dash = subject.merge(first_name: 'Robert')
      expect(subject.object_id).not_to eq new_dash.object_id
    end

    it 'merges the given hash' do
      new_dash = subject.merge(first_name: 'Robert', email: 'robert@example.com')
      expect(new_dash.first_name).to eq 'Robert'
      expect(new_dash.email).to eq 'robert@example.com'
    end

    it 'fails with non-existent properties' do
      expect { subject.merge(middle_name: 'James') }
        .to raise_error(*no_property_error('middle_name'))
    end

    it 'errors out when attempting to set a required property to nil' do
      expect { subject.merge(first_name: nil) }
        .to raise_error(*property_required_error('first_name'))
    end

    context 'given a block' do
      it "sets merged key's values to the block's return value" do
        expect(subject.merge(first_name: 'Jim') do |key, oldval, newval|
          "#{key}: #{newval} #{oldval}"
        end.first_name).to eq 'first_name: Jim Bob'
      end
    end
  end

  describe '#merge!' do
    it 'modifies the existing instance of the Dash' do
      original_dash = subject.merge!(first_name: 'Robert')
      expect(subject.object_id).to eq original_dash.object_id
    end

    it 'merges the given hash' do
      subject.merge!(first_name: 'Robert', email: 'robert@example.com')
      expect(subject.first_name).to eq 'Robert'
      expect(subject.email).to eq 'robert@example.com'
    end

    it 'fails with non-existent properties' do
      expect { subject.merge!(middle_name: 'James') }.to raise_error(NoMethodError)
    end

    it 'errors out when attempting to set a required property to nil' do
      expect { subject.merge!(first_name: nil) }.to raise_error(ArgumentError)
    end

    context 'given a block' do
      it "sets merged key's values to the block's return value" do
        expect(subject.merge!(first_name: 'Jim') do |key, oldval, newval|
          "#{key}: #{newval} #{oldval}"
        end.first_name).to eq 'first_name: Jim Bob'
      end
    end
  end

  describe 'properties' do
    it 'lists defined properties' do
      expect(described_class.properties).to eq Set.new(%i[first_name email count])
    end

    it 'checks if a property exists' do
      expect(described_class).to be_property(:first_name)
      expect(described_class).not_to be_property('first_name')
    end

    it 'checks if a property is required' do
      expect(described_class).to be_required(:first_name)
      expect(described_class).not_to be_required('first_name')
    end

    it 'does not include properties from a subclass' do
      expect(described_class).not_to be_property(:last_name)
    end

    it 'lists declared defaults' do
      expect(described_class.defaults).to eq(count: 0)
    end

    it 'allows properties that end in bang' do
      expect(PropertyBangTest).to be_property(:important!)
    end
  end

  describe '#replace' do
    before { subject.replace(first_name: 'Cain') }

    it 'return self' do
      expect(subject.replace(first_name: 'Abel', email: 'bar').object_id).to eq subject.object_id
    end

    it 'allows a no-op replacement of a frozen empty Dash' do
      dash = Hashie::Dash.new.freeze

      expect(dash.replace({})).to equal(dash)
    end

    it 'sets all specified keys to their corresponding values' do
      expect(subject.first_name).to eq 'Cain'
    end

    it 'leaves only specified keys and keys with default values' do
      expect(subject.keys.sort_by(&:to_s)).to eq %i[count first_name]
      expect(subject.email).to be_nil
      expect(subject[:count]).to eq 0
    end

    context 'when replacing keys with default values' do
      before { subject.replace(first_name: 'Cain', count: 3) }

      it 'sets all specified keys to their corresponding values' do
        expect(subject[:count]).to eq 3
      end
    end
  end

  describe '#replace with Proc defaults' do
    let(:record_class) do
      Class.new(Hashie::Dash) do
        property :name, default: 'none'
        property :tags, default: -> { [] }
        property :label, default: ->(dash) { dash[:name].upcase }, required: true
      end
    end

    it 'calls zero- and one-argument defaults using the replacement values' do
      dash = record_class.new(name: 'before')
      original_tags = dash[:tags]

      expect(dash.replace(name: 'after')).to equal(dash)
      expect(dash.to_h).to eq(name: 'after', tags: [], label: 'AFTER')
      expect(dash[:tags]).not_to equal(original_tags)
    end

    it 'preserves the set of instance variables' do
      dash = record_class.new

      expect { dash.replace(name: 'after') }.not_to change(dash, :instance_variables)
    end

    it 'keeps values explicitly supplied for defaulted properties' do
      dash = record_class.new
      supplied = ['custom']

      dash.replace(label: 'explicit', tags: supplied)
      expect(dash[:label]).to eq('explicit')
      expect(dash[:tags]).to equal(supplied)

      dash.replace(label: 'explicit', tags: nil)
      expect(dash.key?(:tags)).to be(true)
      expect(dash[:tags]).to be_nil

      supplied_proc = -> { 'provided' }
      dash.replace(label: 'explicit', tags: supplied_proc)
      expect(dash.to_h[:tags]).to equal(supplied_proc)
    end

    it 'keeps nil visible to a default that reads the replacement values' do
      klass = Class.new(Hashie::Dash) do
        property :source
        property :derived, default: ->(dash) { dash[:source] }
      end
      dash = klass.new(source: 'original')
      dash.default = 'unset'

      expect(dash.replace(source: nil).to_h).to eq(source: nil, derived: nil)
    end

    it 'checks a nil value against the resolved Proc default' do
      klass = Class.new(Hashie::Dash) do
        property :name
        property :active, default: ->(dash) { dash[:name] == 'required' }
        property :value, required: -> { active.nil? || active }
      end
      dash = klass.new(name: 'required', value: 'original')

      expect(dash.replace(name: 'optional', value: nil).to_h).to eq(name: 'optional', active: false, value: nil)
      expect { dash.replace(name: 'required', value: nil) }.to raise_error(ArgumentError, /the property `value`/)
      expect(dash.to_h).to eq(name: 'optional', active: false, value: nil)
    end

    it 'restores the original values when a replacement default raises' do
      klass = Class.new(Hashie::Dash) do
        property :value
        property :derived, default: -> { raise TypeError, 'default lookup failed' }
      end
      dash = klass.new(value: 'before', derived: 'provided')

      expect { dash.replace(value: 'after') }.to raise_error(TypeError, 'default lookup failed')
      expect(dash.to_h).to eq(value: 'before', derived: 'provided')
      expect(dash.instance_variables).to be_empty
    end

    it 'restores deferred requirement checks after a nested replacement' do
      klass = Class.new(Hashie::Dash) do
        factory = lambda do |dash|
          dash.replace(derived: nil, value: 'nested')
          dash[:value] = nil
          'resolved'
        end
        property :derived, default: factory
        property :value, required: -> { derived.nil? }
      end
      dash = klass.new(derived: 'original')

      expect(dash.replace({}).to_h).to eq(derived: 'resolved', value: nil)
      expect(dash.instance_variables).to be_empty
    end

    it 'raises for a frozen Dash with Proc defaults' do
      dash = record_class.new(name: 'before').freeze

      expect { dash.replace(name: 'after') }.to raise_error(FrozenError)
      expect(dash.to_h).to eq(name: 'before', tags: [], label: 'BEFORE')
      expect(dash.instance_variables).to be_empty
    end

    it 'respects supplied string keys with indifferent access' do
      klass = Class.new(record_class) { include Hashie::Extensions::IndifferentAccess }
      dash = klass.new(name: 'before')

      dash.replace('name' => 'after', 'tags' => nil)
      expect(dash[:label]).to eq('AFTER')
      expect(dash.key?('tags')).to be(true)
      expect(dash['tags']).to be_nil
    end
  end

  describe '#replace with conditional requirements' do
    let(:record_class) do
      Class.new(Hashie::Dash) do
        property :name
        property :value, required: -> { name == 'required' }
      end
    end

    shared_examples 'validation of the replacement values' do
      it 'allows nil when the replacement makes the property optional' do
        dash = record_class.new(name: 'required', value: 1)

        dash.replace(value: nil, name: 'optional')

        expect(dash[:name]).to eq('optional')
        expect(dash[:value]).to be_nil
      end

      it 'rolls back when the replacement makes the nil property required' do
        dash = record_class.new(name: 'optional', value: 1)

        expect { dash.replace(value: nil, name: 'required') }.to raise_error(ArgumentError, /the property `value`/)
        expect(dash[:name]).to eq('optional')
        expect(dash[:value]).to eq(1)
      end
    end

    context 'without a Proc default' do
      it_behaves_like 'validation of the replacement values'
    end

    context 'with an unrelated Proc default' do
      let(:record_class) do
        Class.new(super()) { property :tags, default: -> { [] } }
      end

      it_behaves_like 'validation of the replacement values'
    end
  end

  describe '#replace with required properties' do
    subject { dash_class.new(name: 'Ada', email: 'ada@example.org', age: 36) }

    let(:dash_class) do
      Class.new(Hashie::Dash) do
        def self.name
          'Person'
        end

        property :name, required: true
        property :email
        property :age
        property :role, required: true, default: 'user'
        property :phone, required: -> { email.nil? }, message: 'is required without an email'
        property :guardian, required: :minor?
        property :city, required: :country
        property :country

        def minor?
          !age.nil? && age < 18
        end
      end
    end

    let(:unchanged) do
      {
        name: 'Ada', email: 'ada@example.org', age: 36, role: 'user',
        phone: nil, guardian: nil, city: nil, country: nil
      }
    end

    it 'raises when a required property is missing' do
      expect { subject.replace(email: 'grace@example.org') }.to raise_error(
        ArgumentError, 'the property `name` is required for `Person`'
      )
    end

    it 'raises when a required property is nil' do
      expect { subject.replace(name: nil, email: 'grace@example.org') }.to raise_error(
        ArgumentError, 'the property `name` is required for `Person`'
      )
    end

    it 'raises for an empty hash' do
      expect { subject.replace({}) }.to raise_error(ArgumentError, 'the property `name` is required for `Person`')
    end

    it 'leaves the Dash unchanged when a required property is missing' do
      expect { subject.replace(email: 'grace@example.org', age: 37) }.to raise_error(ArgumentError)
      expect(subject.to_h).to eq(unchanged)
      expect(subject.keys).to eq(%i[name email age role])
    end

    it 'leaves the Dash unchanged when a required property is nil' do
      expect { subject.replace(email: 'grace@example.org', name: nil) }.to raise_error(ArgumentError)
      expect(subject.to_h).to eq(unchanged)
    end

    it 'leaves the Dash unchanged when a property is not declared' do
      expect { subject.replace(name: 'Grace', nickname: 'Amazing') }.to raise_error(
        NoMethodError, 'the property `nickname` is not defined for `Person`'
      )
      expect(subject.to_h).to eq(unchanged)
    end

    it 'replaces the values when the required properties are given' do
      expect(subject.replace(name: 'Grace', email: 'grace@example.org')).to equal(subject)
      expect(subject.to_h).to eq(unchanged.merge(name: 'Grace', email: 'grace@example.org', age: nil))
      expect(subject.keys).to eq(%i[name email role])
    end

    it 'restores the default of a required property' do
      subject.role = 'admin'
      subject.replace(name: 'Grace', email: 'grace@example.org')
      expect(subject.role).to eq('user')
    end

    it 'raises when a required property with a default is set to nil' do
      expect { subject.replace(name: 'Grace', email: 'grace@example.org', role: nil) }.to raise_error(
        ArgumentError, 'the property `role` is required for `Person`'
      )
      expect(subject.to_h).to eq(unchanged)
    end

    it 'raises with the custom message when a Proc makes a property required' do
      expect { subject.replace(name: 'Grace') }.to raise_error(
        ArgumentError, 'the property `phone` is required without an email'
      )
      expect(subject.to_h).to eq(unchanged)
    end

    it 'accepts the property a Proc requires' do
      subject.replace(name: 'Grace', phone: '555-0100')
      expect(subject.to_h).to eq(unchanged.merge(name: 'Grace', email: nil, age: nil, phone: '555-0100'))
    end

    it 'checks a Proc against the new values' do
      subject.replace(name: 'Grace', phone: '555-0100')
      expect { subject.replace(name: 'Grace', email: 'grace@example.org') }.not_to raise_error
      expect(subject.phone).to be_nil
    end

    it 'raises when a method makes a property required' do
      expect { subject.replace(name: 'Grace', email: 'grace@example.org', age: 12) }.to raise_error(
        ArgumentError, 'the property `guardian` is required for `Person`'
      )
      expect(subject.to_h).to eq(unchanged)
    end

    it 'accepts the property a method requires' do
      subject.replace(name: 'Grace', email: 'grace@example.org', age: 12, guardian: 'Ada')
      expect(subject.guardian).to eq('Ada')
    end

    it 'raises when another property makes a property required' do
      expect { subject.replace(name: 'Grace', email: 'grace@example.org', country: 'UK') }.to raise_error(
        ArgumentError, 'the property `city` is required for `Person`'
      )
      expect(subject.to_h).to eq(unchanged)
    end

    it 'accepts the property another property requires' do
      subject.replace(name: 'Grace', email: 'grace@example.org', country: 'UK', city: 'London')
      expect(subject.city).to eq('London')
    end

    it 'accepts its own values' do
      subject.replace(subject)
      expect(subject.to_h).to eq(unchanged)
    end

    it 'raises for a subclass' do
      subclass = Class.new(dash_class) { property :team, required: true }
      dash = subclass.new(name: 'Ada', email: 'ada@example.org', team: 'core')
      expect { dash.replace(name: 'Grace', email: 'grace@example.org') }.to raise_error(
        ArgumentError, /the property `team` is required/
      )
      expect(dash.team).to eq('core')
    end

    it 'raises for a frozen Dash' do
      subject.freeze
      expect { subject.replace(name: 'Grace', email: 'grace@example.org') }.to raise_error(FrozenError)
      expect(subject.name).to eq('Ada')
    end

    it 'raises for a Trash that is given no translated required property' do
      trash_class = Class.new(Hashie::Trash) do
        property :first_name, from: :firstName, required: true
        property :email
      end
      trash = trash_class.new(firstName: 'Ada')
      expect { trash.replace(email: 'ada@example.org') }.to raise_error(
        ArgumentError, /the property `first_name` is required/
      )
      expect(trash.to_h).to eq(first_name: 'Ada', email: nil)
      expect(trash.replace(firstName: 'Grace').to_h).to eq(first_name: 'Grace', email: nil)
    end

    it 'raises for a frozen Dash before it checks the argument' do
      subject.freeze
      expect { subject.replace(email: 'grace@example.org') }.to raise_error(FrozenError)
      expect(subject.to_h).to eq(unchanged)
    end

    it 'raises for an argument that is not a hash' do
      expect { subject.replace(1) }.to raise_error(TypeError)
      expect(subject.to_h).to eq(unchanged)
    end

    it 'keeps the default of the hash' do
      subject.default = 'none'
      subject.replace(name: 'Grace', email: 'grace@example.org')
      expect(subject.default).to eq('none')
    end

    it 'writes through []= of a subclass' do
      subclass = Class.new(dash_class) do
        attr_reader :written

        def []=(property, value)
          (@written ||= []) << property
          super
        end
      end
      dash = subclass.new(name: 'Ada', email: 'ada@example.org')
      dash.written.clear
      dash.replace(name: 'Grace', email: 'grace@example.org')
      expect(dash.written).to eq(%i[role name email])
    end

    {
      'Hashie::Extensions::Coercion' => Hashie::Extensions::Coercion,
      'Hashie::Extensions::Dash::Coercion' => Hashie::Extensions::Dash::Coercion
    }.each do |name, extension|
      context "with #{name}" do
        orders = {
          'alone' => [extension],
          'before IndifferentAccess' => [extension, Hashie::Extensions::IndifferentAccess],
          'after IndifferentAccess' => [Hashie::Extensions::IndifferentAccess, extension]
        }

        orders.each do |order, modules|
          context order do
            let(:coercing_class) do
              Class.new(Hashie::Dash) do
                modules.each { |mod| include mod }

                property :name, required: true
                property :age
                property :role, default: 'user'

                coerce_key :age, Integer
              end
            end

            it 'raises when a required property is missing' do
              dash = coercing_class.new(name: 'Ada', age: 36)
              expect { dash.replace(age: '37') }.to raise_error(ArgumentError, /the property `name` is required/)
              expect(dash[:name]).to eq('Ada')
              expect(dash[:age]).to eq(36)
            end

            it 'coerces the values and restores the defaults' do
              dash = coercing_class.new(name: 'Ada', role: 'admin')
              dash.replace(name: 'Grace', age: '37')
              expect(dash[:name]).to eq('Grace')
              expect(dash[:age]).to eq(37)
              expect(dash[:role]).to eq('user')
            end
          end
        end
      end
    end

    context 'with Hashie::Extensions::Dash::Lazy' do
      let(:lazy_class) do
        Class.new(Hashie::Dash) do
          include Hashie::Extensions::Dash::Lazy

          property :name, required: true
          property :email
        end
      end

      it 'raises when a required property is missing and there is no loader' do
        dash = lazy_class.new(name: 'Ada')
        expect { dash.replace(email: 'ada@example.org') }.to raise_error(
          ArgumentError, /the property `name` is required/
        )
        expect(dash.to_h).to eq(name: 'Ada', email: nil)
      end

      it 'leaves a missing required property to the loader' do
        dash = lazy_class.new { |key| "lazy #{key}" }
        dash.replace(email: 'ada@example.org')
        expect(dash.keys).to eq(%i[email])
        expect(dash.name).to eq('lazy name')
      end
    end

    it 'does not require anything of a Dash without required properties' do
      dash = DashNoRequiredTest.new(first_name: 'Ada', count: 3)
      expect(dash.replace(email: 'ada@example.org').to_h).to eq(first_name: nil, email: 'ada@example.org', count: 0)
    end
  end

  describe '#update_attributes!(params)' do
    let(:params) { { first_name: 'Alice', email: 'alice@example.com' } }

    context 'when there is coercion' do
      subject { DashWithCoercion.new(params_before) }

      let(:params_before) do
        { city: 'nyc', person: { first_name: 'Bob', email: 'bob@example.com' } }
      end
      let(:params_after) do
        { city: 'sfo', person: { first_name: 'Alice', email: 'alice@example.com' } }
      end

      it 'update the attributes' do
        expect(subject.person.first_name).to eq params_before[:person][:first_name]
        subject.update_attributes!(params_after)
        expect(subject.person.first_name).to eq params_after[:person][:first_name]
      end
    end

    it 'update the attributes' do
      subject.update_attributes!(params)
      expect(subject.first_name).to eq params[:first_name]
      expect(subject.email).to eq params[:email]
      expect(subject[:count]).to eq subject.class.defaults[:count]
    end

    context 'when required property is update to nil' do
      let(:params) { { first_name: nil, email: 'alice@example.com' } }

      it 'raise an ArgumentError' do
        expect { subject.update_attributes!(params) }.to raise_error(ArgumentError)
      end
    end

    context 'when a default property is update to nil' do
      let(:params) { { count: nil, email: 'alice@example.com' } }

      it 'set the property back to the default value' do
        subject.update_attributes!(params)
        expect(subject.email).to eq params[:email]
        expect(subject[:count]).to eq subject.class.defaults[:count]
      end
    end

    context 'when a default value cannot be duped' do
      let(:klass) do
        Class.new(Hashie::Dash) do
          property :thing, default: Object.new.singleton_class
        end
      end

      it 'falls back to using the original default value' do
        instance = klass.new(thing: nil)
        instance.update_attributes!(thing: nil)
        expect(instance.thing).to eq klass.defaults[:thing]
      end
    end

    context 'codependent attributes' do
      let(:codependent) do
        Class.new(Hashie::Dash) do
          property :a, required: -> { b.nil? }, message: 'is required if b is not set'
          property :b, required: -> { a.nil? }, message: 'is required if a is not set'
          property :c, default: -> { 'c' }
        end
      end

      it 'does not raise an error when only the first property is set' do
        expect { codependent.new(a: 'ant', b: nil) }.not_to raise_error
      end

      it 'does not raise an error when only the second property is set' do
        expect { codependent.new(a: nil, b: 'bat') }.not_to raise_error
      end

      it 'does not raise an error when both properties are set' do
        expect { codependent.new(a: 'ant', b: 'bat') }.not_to raise_error
      end

      it 'raises an error when neither property is set' do
        expect { codependent.new(a: nil, b: nil) }.to raise_error(ArgumentError)
      end

      context 'exporting nil values' do
        describe '#to_h' do
          it 'does not prune nil values' do
            expect(codependent.new(a: 'hi', b: nil).to_h).to eq(a: 'hi', b: nil, c: 'c')
            expect(codependent.new(a: 'hi', b: nil, c: nil).to_hash).to eq(a: 'hi', b: nil, c: 'c')
            expect(codependent.new(a: 'hi', b: nil).merge(c: nil).to_h).to(
              eq(a: 'hi', b: nil, c: nil)
            )
          end
        end

        describe '#to_hash' do
          it 'does not prune nil values' do
            expect(codependent.new(a: 'hi', b: nil).to_hash).to eq(a: 'hi', b: nil, c: 'c')
            expect(codependent.new(a: 'hi', b: nil, c: nil).to_hash).to eq(a: 'hi', b: nil, c: 'c')
            expect(codependent.new(a: 'hi', b: nil).merge(c: nil).to_hash).to(
              eq(a: 'hi', b: nil, c: nil)
            )
          end
        end

        describe '**' do
          # NOTE: This test is an implementation detail of MRI and may not hold for
          # other Ruby interpreters. But it's important to note in the test suite
          # because it can be surprising for people unfamiliar with the semantics of
          # double-splatting.
          #
          # For more information, see [this link][1]:
          #
          # [1]: https://github.com/hashie/hashie/issues/353#issuecomment-363294886
          it 'prunes nil values because they are not set in the dash' do
            dash = codependent.new(a: 'hi', b: nil)

            expect(**dash).to eq(a: 'hi', c: 'c')
          end
        end
      end
    end
  end
end

describe Hashie::Dash do
  before do
    @top = Class.new(described_class)
    @middle = Class.new(@top)
    @bottom = Class.new(@middle)
  end

  it 'reports empty properties when nothing defined' do
    expect(@top.properties).to be_empty
    expect(@top.defaults).to be_empty
  end

  it 'inherits properties downwards' do
    @top.property :echo
    expect(@middle.properties).to include(:echo)
    expect(@bottom.properties).to include(:echo)
  end

  it 'does not inherit properties upwards' do
    @middle.property :echo
    expect(@top.properties).not_to include(:echo)
    expect(@bottom.properties).to include(:echo)
  end

  it 'allows overriding a default on an existing property' do
    @top.property :echo
    @middle.property :echo, default: 123
    expect(@bottom.properties.to_a).to eq [:echo]
    expect(@bottom.new.echo).to eq 123
  end

  it 'allows clearing an existing default' do
    @top.property :echo
    @middle.property :echo, default: 123
    @bottom.property :echo
    expect(@bottom.properties.to_a).to eq [:echo]
    expect(@bottom.new.echo).to be_nil
  end

  it 'allows nil defaults' do
    @bottom.property :echo, default: nil
    expect(@bottom.new).to have_key(:echo)
    expect(@bottom.new).not_to have_key('echo')
  end

  context 'exporting nil values' do
    let(:test) do
      Class.new(Hashie::Dash) do
        property :foo
        property :bar
      end
    end

    describe '#to_h' do
      it 'does not prune nil values' do
        expect(test.new(foo: 'hi', bar: nil).to_h).to eq(foo: 'hi', bar: nil)
      end
    end

    describe '#to_hash' do
      it 'does not prune nil values' do
        expect(test.new(foo: 'hi', bar: nil).to_hash).to eq(foo: 'hi', bar: nil)
      end
    end

    describe '**' do
      # NOTE: This test is an implementation detail of MRI and may not hold for
      # other Ruby interpreters. But it's important to note in the test suite
      # because it can be surprising for people unfamiliar with the semantics of
      # double-splatting.
      #
      # For more information, see [this link][1]:
      #
      # [1]: https://github.com/hashie/hashie/issues/353#issuecomment-363294886
      it 'prunes nil values because they are not set in the dash' do
        dash = test.new(foo: 'hi', bar: nil)

        expect(**dash).to eq(foo: 'hi')
      end
    end
  end

  describe '#deep_transform_keys' do
    subject(:dash) { test.new(foo_bar: 'bar', foo_baz: 'baz') }

    let(:test) do
      Class.new(Hashie::Dash) do
        property :foo_bar
        property :foo_baz, required: true
      end
    end

    it 'returns a plain Hash with transformed keys' do
      transformed = dash.deep_transform_keys(&:to_s)
      expect(transformed).to eq('foo_bar' => 'bar', 'foo_baz' => 'baz')
    end

    it 'deep transforms keys of nested hash values' do
      nested_test = Class.new(Hashie::Dash) do
        property :foo_bar
        property :foo_baz, required: true
      end
      dash = nested_test.new(foo_bar: { nested_key: 'value' }, foo_baz: 'baz')

      transformed = dash.deep_transform_keys(&:to_s)
      expect(transformed).to eq('foo_bar' => { 'nested_key' => 'value' }, 'foo_baz' => 'baz')
    end

    it 'does not raise when required properties are present' do
      expect { dash.deep_transform_keys(&:to_s) }.not_to raise_error
    end

    it 'transforms hash keys inside nested arrays without changing the source' do
      nested = [{ nested_key: [{ inner_key: 'value' }, nil, false] }]
      dash.foo_bar = nested

      expect(dash.deep_transform_keys(&:to_s))
        .to eq('foo_bar' => [{ 'nested_key' => [{ 'inner_key' => 'value' }, nil, false] }], 'foo_baz' => 'baz')
      expect(dash.foo_bar).to eq(nested)
      expect(dash.foo_bar.first).to have_key(:nested_key)
    end
  end
end

describe SubclassedTest do
  subject { described_class.new(first_name: 'Bob', last_name: 'McNob', email: 'bob@example.com') }

  describe '[:count]' do
    subject { super()[:count] }

    it { is_expected.to be_zero }
  end

  it { is_expected.to respond_to(:first_name) }
  it { is_expected.to respond_to(:first_name=) }
  it { is_expected.to respond_to(:last_name) }
  it { is_expected.to respond_to(:last_name=) }

  it 'has one additional property' do
    expect(described_class).to be_property(:last_name)
  end

  it "didn't override superclass inheritance logic" do
    expect(described_class.instance_variable_get('@inheritance_test')).to be_truthy
  end
end

class ConditionallyRequiredTest < Hashie::Dash
  property :username
  property :password, required: -> { !username.nil? }, message: 'must be set, too'
end

describe ConditionallyRequiredTest do
  it 'does not allow a conditionally required property to be set to nil if required' do
    expect { described_class.new(username: 'bob.smith', password: nil) }
      .to raise_error(ArgumentError, 'the property `password` must be set, too')
  end

  it 'allows a conditionally required property to be set to nil if not required' do
    expect { described_class.new(username: nil, password: nil) }.not_to raise_error
  end

  it 'allows a conditionally required property to be set if required' do
    expect { described_class.new(username: 'bob.smith', password: '$ecure!') }
      .not_to raise_error
  end
end

class SymbolConditionallyRequiredTest < Hashie::Dash
  property :username
  property :password, required: :username_present?, message: 'must be set, too.'

  def username_present?
    !username.nil?
  end
end

describe SymbolConditionallyRequiredTest do
  it 'does not allow a conditionally required property to be set to nil if required via a symbol condition' do
    expect { described_class.new(username: 'bob.smith', password: nil) }
      .to raise_error(ArgumentError, 'the property `password` must be set, too.')
  end

  it 'allows a conditionally required property to be set to nil if not required via a symbol condition' do
    expect { described_class.new(username: nil, password: nil) }.not_to raise_error
  end
end

class MixedPropertiesTest < Hashie::Dash
  property :symbol
  property 'string'
end

describe MixedPropertiesTest do
  subject { described_class.new('string' => 'string', symbol: 'symbol') }

  it { is_expected.to respond_to('string') }
  it { is_expected.to respond_to(:symbol) }

  it 'property?' do
    expect(described_class).to be_property('string')
    expect(described_class).to be_property(:symbol)
  end

  it 'fetch' do
    expect(subject['string']).to eq('string')
    expect { subject[:string] }.to raise_error(NoMethodError)
    expect(subject[:symbol]).to eq('symbol')
    expect { subject['symbol'] }.to raise_error(NoMethodError)
  end

  it 'double define' do
    klass = Class.new(MixedPropertiesTest) do
      property 'symbol'
    end
    instance = klass.new(symbol: 'one', 'symbol' => 'two')
    expect(instance[:symbol]).to eq('one')
    expect(instance['symbol']).to eq('two')
  end

  it 'assign' do
    subject['string'] = 'updated'
    expect(subject['string']).to eq('updated')

    expect { subject[:string] = 'updated' }.to raise_error(NoMethodError)

    subject[:symbol] = 'updated'
    expect(subject[:symbol]).to eq('updated')

    expect { subject['symbol'] = 'updated' }.to raise_error(NoMethodError)
  end
end

context 'Dynamic Dash Class' do
  it 'define property' do
    klass       = Class.new(Hashie::Dash)
    my_property = 'my_property'
    my_orig     = my_property.dup

    klass.property(my_property)

    expect(my_property).to eq(my_orig)
  end
end

context 'with method access' do
  class DashWithMethodAccess < Hashie::Dash
    include Hashie::Extensions::IndifferentAccess
    include Hashie::Extensions::MethodQuery

    property :test
  end

  subject(:dash) { DashWithMethodAccess.new(test: 'value') }

  describe '#test' do
    subject { dash[:test] }

    it { is_expected.to eq('value') }
  end

  describe '#test?' do
    subject { dash.test? }

    it { is_expected.to be true }
  end
end

RSpec.describe Hashie::Dash do
  let(:test) do
    Class.new(Hashie::Dash) do
      property :description, default: ''
    end
  end

  it_behaves_like 'Dash default handling', :description
end

module SerializationFixtures
  class Dash < Hashie::Dash
    property :name, required: true
    property :child
    property :entries
  end
end

describe SerializationFixtures::Dash do
  context 'when serialized' do
    let(:child) { described_class.new(name: 'child') }
    let(:source) do
      described_class.new(
        name: 'parent', child: child, entries: [nil, false, true, 42, 1.5, child]
      )
    end

    %i[yaml marshal].each do |serializer|
      context "through #{serializer}" do
        let(:recovered) do
          if serializer == :yaml
            yaml = Psych.dump(source)
            # Load only trusted YAML generated by this test.
            Psych.respond_to?(:unsafe_load) ? Psych.unsafe_load(yaml) : Psych.load(yaml)
          else
            Marshal.load(Marshal.dump(source))
          end
        end

        it 'preserves classes and values at every level' do
          expect(recovered).to be_an_instance_of(described_class)
          expect(recovered).to eq source
          expect(recovered[:child]).to be_an_instance_of(described_class)
          expect(recovered[:child][:name]).to eq 'child'
          expect(recovered[:entries].last).to be_an_instance_of(described_class)
          expect(recovered[:entries].last[:name]).to eq 'child'
        end

        it 'creates independent objects and nested containers' do
          expect(recovered).not_to equal(source)
          expect(recovered[:child]).not_to equal(source[:child])
          expect(recovered[:entries]).not_to equal(source[:entries])
          recovered[:child][:name] = 'changed'
          recovered[:entries] << 'added'

          expect(source[:child][:name]).to eq 'child'
          expect(source[:entries].size).to eq 6
        end

        it 'preserves method access' do
          expect(recovered.name).to eq 'parent'
          expect(recovered.child.name).to eq 'child'
        end

        it 'preserves required and declared property validation' do
          expect { recovered.name = nil }.to raise_error(ArgumentError)
          expect { recovered[:unknown] = 'value' }.to raise_error(NoMethodError)
        end
      end
    end
  end
end
