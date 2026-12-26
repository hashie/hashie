# frozen_string_literal: true

require 'spec_helper'

describe Hashie::Extensions::Dash::IndifferentAccess do
  class TrashWithIndifferentAccess < Hashie::Trash
    include Hashie::Extensions::Dash::IndifferentAccess

    property :per_page, transform_with: lambda(&:to_i)
    property :total, from: :total_pages
  end

  class DashWithIndifferentAccess < Hashie::Dash
    include Hashie::Extensions::Dash::IndifferentAccess

    property :name
  end

  class RequiredDashWithIndifferentAccess < Hashie::Dash
    include Hashie::Extensions::IndifferentAccess

    property :name, required: true
    property :email, required: true, message: 'must be set'
    property :age
  end

  context 'when included in Trash' do
    subject { TrashWithIndifferentAccess.new(params) }

    let(:params) { { per_page: '1', total_pages: 2 } }

    it 'gets the expected behaviour' do
      expect(subject.per_page).to eq params[:per_page].to_i
      expect(subject.total).to eq params[:total_pages]
    end
  end

  context 'when included in Dash' do
    let(:patch) { Hashie::Extensions::Dash::IndifferentAccess::ClassMethods }
    let(:dash_class) { Class.new(Hashie::Dash) }

    it 'extends with the patch once' do
      expect(patch).to receive(:extended).with(dash_class).once
      dash_class.send(:include, described_class)
    end
  end

  context 'initialized with' do
    it 'string' do
      instance = DashWithIndifferentAccess.new('name' => 'Name')
      expect(instance.name).to eq('Name')
      expect(instance['name']).to eq('Name')
      expect(instance[:name]).to eq('Name')
      expect(instance.inspect).to eq('#<DashWithIndifferentAccess name="Name">')
      expect(instance.to_hash).to eq('name' => 'Name')
    end

    it 'key' do
      instance = DashWithIndifferentAccess.new(name: 'Name')
      expect(instance.name).to eq('Name')
      expect(instance['name']).to eq('Name')
      expect(instance[:name]).to eq('Name')
      expect(instance.inspect).to eq('#<DashWithIndifferentAccess name="Name">')
      expect(instance.to_hash).to eq('name' => 'Name')
    end
  end

  it 'updates' do
    instance = DashWithIndifferentAccess.new
    instance['name'] = 'Updated String'
    expect(instance.name).to eq('Updated String')
    instance[:name] = 'Updated Symbol'
    expect(instance.name).to eq('Updated Symbol')
    instance.name = 'Updated Method'
    expect(instance.name).to eq('Updated Method')
  end

  context 'with a required property' do
    subject { dash_class.new(name: 'Ada', email: 'ada@example.org') }

    let(:dash_class) { RequiredDashWithIndifferentAccess }
    let(:error) { "the property `name` is required for `#{dash_class.name}`" }

    it 'reports required properties by string or symbol' do
      expect(dash_class.required?(:name)).to be true
      expect(dash_class.required?('name')).to be true
      expect(dash_class.required?(:age)).to be false
      expect(dash_class.required?('age')).to be false
      expect(dash_class.required?('missing')).to be false
    end

    [:name, 'name'].each do |key|
      context "set to nil with the #{key.class.name.downcase} key" do
        it 'raises from []=' do
          expect { subject[key] = nil }.to raise_error(ArgumentError, error)
        end

        it 'raises from store' do
          expect { subject.store(key, nil) }.to raise_error(ArgumentError, error)
        end

        it 'raises from merge!' do
          expect { subject.merge!(key => nil) }.to raise_error(ArgumentError, error)
        end

        it 'raises from merge! with a block' do
          expect { subject.merge!(key => 'Grace') { nil } }.to raise_error(ArgumentError, error)
        end

        it 'raises from update' do
          expect { subject.update(key => nil) }.to raise_error(ArgumentError, error)
        end

        it 'raises from update_attributes!' do
          expect { subject.update_attributes!(key => nil) }.to raise_error(ArgumentError, error)
        end

        it 'raises from replace' do
          expect { subject.replace(key => nil, email: 'ada@example.org') }.to raise_error(ArgumentError, error)
        end

        it 'raises from new' do
          expect { dash_class.new(key => nil, email: 'ada@example.org') }.to raise_error(ArgumentError, error)
        end
      end
    end

    it 'raises from the method writer' do
      expect { subject.name = nil }.to raise_error(ArgumentError, error)
    end

    it 'keeps the value after a rejected write' do
      expect { subject['name'] = nil }.to raise_error(ArgumentError)
      expect { subject.merge!(name: nil) }.to raise_error(ArgumentError)
      expect(subject.name).to eq('Ada')
    end

    it 'raises with the custom message' do
      [:email, 'email'].each do |key|
        expect { subject[key] = nil }.to raise_error(ArgumentError, 'the property `email` must be set')
      end
    end

    it 'accepts a value' do
      subject['name'] = 'Grace'
      subject.merge!(name: 'Joan')
      expect(subject.name).to eq('Joan')
    end

    it 'accepts nil for a property that is not required' do
      subject['age'] = nil
      subject.merge!(age: nil)
      expect(subject.age).to be_nil
    end

    it 'raises for a subclass' do
      subclass = Class.new(dash_class)
      expect(subclass.required?('name')).to be true
      expect { subclass.new(name: 'Ada', email: 'ada@example.org')['name'] = nil }.to raise_error(ArgumentError, error)
    end

    it 'raises for a property declared with a string' do
      klass = Class.new(Hashie::Dash) do
        include Hashie::Extensions::IndifferentAccess

        property 'name', required: true, message: 'must be set'
      end
      expect(klass.required?(:name)).to be true
      [:name, 'name'].each do |key|
        expect { klass.new(name: 'Ada')[key] = nil }.to raise_error(ArgumentError, 'the property `name` must be set')
      end
    end

    it 'raises when the extension is included after the property is declared' do
      dash_class = Class.new(Hashie::Dash) do
        property :name, required: true

        include Hashie::Extensions::Dash::IndifferentAccess
      end
      expect { dash_class.new(name: 'Ada')[:name] = nil }.to raise_error(ArgumentError, /the property `name` is required/)
    end

    it 'raises for a lazy property that loads nil' do
      klass = Class.new(Hashie::Dash) do
        include Hashie::Extensions::Dash::Lazy
        include Hashie::Extensions::IndifferentAccess

        property :name, required: true
      end
      dash = klass.new { nil }
      [:name, 'name'].each do |key|
        expect { dash[key] }.to raise_error(ArgumentError, /the property `name` is required/)
      end
    end

    it 'leaves a Dash without the extension strict about the key type' do
      klass = Class.new(Hashie::Dash) { property :name, required: true }
      expect(klass.required?(:name)).to be true
      expect(klass.required?('name')).to be false
    end
  end

  context 'with a conditionally required property' do
    {
      'a Proc' => -> { strict },
      'a property name' => :strict,
      'a method name' => :strict?
    }.each do |description, condition|
      context "when the condition is #{description}" do
        let(:dash_class) do
          Class.new(Hashie::Dash) do
            include Hashie::Extensions::IndifferentAccess

            property :strict
            property :name, required: condition, message: 'is required when strict'

            def strict?
              strict
            end
          end
        end

        it 'raises when the condition is met' do
          dash = dash_class.new(strict: true, name: 'Ada')
          [:name, 'name'].each do |key|
            expect { dash[key] = nil }.to raise_error(ArgumentError, 'the property `name` is required when strict')
            expect { dash.merge!(key => nil) }.to raise_error(ArgumentError, 'the property `name` is required when strict')
          end
          expect(dash.name).to eq('Ada')
        end

        it 'accepts nil when the condition is not met' do
          dash = dash_class.new(strict: false, name: 'Ada')
          dash['name'] = nil
          expect(dash.name).to be_nil
        end
      end
    end
  end

  context 'with a required property in a Trash' do
    subject { trash_class.new(full_name: 'Ada', age: '36') }

    let(:trash_class) do
      Class.new(Hashie::Trash) do
        include Hashie::Extensions::IndifferentAccess

        property :name, from: :full_name, required: true
        property :age, required: true, transform_with: ->(value) { value&.to_i }
      end
    end

    it 'raises when the translated key is set to nil' do
      [:full_name, 'full_name', :name, 'name'].each do |key|
        expect { subject[key] = nil }.to raise_error(ArgumentError, /the property `name` is required/)
      end
      expect(subject.name).to eq('Ada')
    end

    it 'raises when a transformed property is set to nil' do
      [:age, 'age'].each do |key|
        expect { subject[key] = nil }.to raise_error(ArgumentError, /the property `age` is required/)
      end
      expect(subject.age).to eq(36)
    end
  end

  context 'initialized with both prefers last assignment' do
    it 'string, then symbol' do
      instance = DashWithIndifferentAccess.new('name' => 'First', name: 'Last')
      expect(instance.name).to eq('Last')
      expect(instance['name']).to eq('Last')
      expect(instance[:name]).to eq('Last')
      expect(instance.inspect).to eq('#<DashWithIndifferentAccess name="Last">')
      expect(instance.to_hash).to eq('name' => 'Last')
    end

    it 'symbol then string' do
      instance = DashWithIndifferentAccess.new(name: 'Last', 'name' => 'First')
      expect(instance.name).to eq('First')
      expect(instance['name']).to eq('First')
      expect(instance[:name]).to eq('First')
      expect(instance.inspect).to eq('#<DashWithIndifferentAccess name="First">')
      expect(instance.to_hash).to eq('name' => 'First')
    end
  end

  context 'multiple properties translated from a nested hash' do
    [false, true].each do |string_source|
      [false, true].each do |indifferent_first|
        context "with #{string_source ? 'string' : 'symbol'} sources and " \
                "#{indifferent_first ? 'indifferent access' : 'ignore undeclared'} first" do
          let(:person_class) do
            source = string_source ? 'name' : :name
            first = indifferent_first
            Class.new(Hashie::Trash) do
              include(first ? Hashie::Extensions::IndifferentAccess : Hashie::Extensions::IgnoreUndeclared)
              include(first ? Hashie::Extensions::IgnoreUndeclared : Hashie::Extensions::IndifferentAccess)

              property :first_name, from: source, transform_with: ->(name) { name['first'] }
              property :last_name, from: source, transform_with: ->(name) { name['last'] }
            end
          end

          it 'accepts string and symbol input keys without losing either translation' do
            ['name', :name].each do |key|
              person = person_class.new(key => { 'first' => 'First', 'last' => 'Last' },
                                        'extra' => 1)
              expect(person.first_name).to eq('First')
              expect(person.last_name).to eq('Last')
              expect(person.key?('extra')).to be false
              expect(person_class.property?(key)).to be true
              expect(person_class.property?(:extra)).to be false
            end
          end

          it 'translates again inside a nested Trash' do
            nested_class = person_class
            envelope = Class.new(Hashie::Trash) do
              include Hashie::Extensions::IgnoreUndeclared
              include Hashie::Extensions::IndifferentAccess

              property :person, from: :record, transform_with: lambda { |record|
                nested_class.new(record)
              }
              property :identifier, from: :record, transform_with: ->(record) { record['id'] }
            end
            input = { 'record' => { 'id' => 42,
                                    'name' => { 'first' => 'First', 'last' => 'Last' } } }
            result = envelope.new(input)
            expect(result.identifier).to eq(42)
            expect(result.person.first_name).to eq('First')
            expect(result.person.last_name).to eq('Last')
          end
        end
      end
    end
  end

  it 'accepts a translation source that is also a declared destination without recursing' do
    klass = Class.new(Hashie::Trash) do
      include Hashie::Extensions::IgnoreUndeclared
      include Hashie::Extensions::IndifferentAccess

      property :name, from: :record, transform_with: ->(record) { record['name'] }
      property :initial, from: :name, transform_with: ->(name) { name[0] }
    end
    expect(klass.property?('record')).to be true
    expect(klass.new('record' => { 'name' => 'First' }).initial).to eq('F')
  end
end
