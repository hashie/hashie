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

  %i[merge merge!].each do |method|
    describe "##{method}" do
      let(:instance) { DashWithIndifferentAccess.new(name: 'Ada') }

      it 'merges a Symbol or String key' do
        expect(instance.public_send(method, name: 'Grace').name).to eq('Grace')
        expect(instance.public_send(method, 'name' => 'Joan').name).to eq('Joan')
      end

      it 'resolves conflicts with a block' do
        merged = instance.public_send(method, name: ' Lovelace') { |_key, old, new| old + new }

        expect(merged).to be_a(DashWithIndifferentAccess)
        expect(merged.name).to eq('Ada Lovelace')
      end

      it 'raises for an undeclared property' do
        expect { instance.public_send(method, age: 36) { |_key, _old, new| new } }.to raise_error(NoMethodError)
      end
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

  context 'updated with a hash that has indifferent access' do
    extensions = {
      'Hashie::Extensions::IndifferentAccess' => Hashie::Extensions::IndifferentAccess,
      'Hashie::Extensions::Dash::IndifferentAccess' => described_class
    }

    def indifferent(hash)
      Hashie::Extensions::IndifferentAccess.inject(hash)
    end

    extensions.each do |name, extension|
      context "with #{name}" do
        subject { dash_class.new(name: 'Ada', age: 36) }

        let(:dash_class) do
          Class.new(Hashie::Dash) do
            include extension
            include Hashie::Extensions::Coercion

            def self.name
              'Person'
            end

            property :name, required: true
            property :age
            property :email, required: -> { age.nil? }, message: 'is required without an age'

            coerce_key :age, Integer
          end
        end

        %i[update merge!].each do |method|
          describe "##{method}" do
            it 'sets the values' do
              subject.public_send(method, indifferent(name: 'Grace', age: 37))
              expect(subject.to_h).to eq('name' => 'Grace', 'age' => 37, 'email' => nil)
            end

            it 'raises for a required property set to nil' do
              expect { subject.public_send(method, indifferent(name: nil)) }.to raise_error(
                ArgumentError, 'the property `name` is required for `Person`'
              )
              expect(subject.name).to eq('Ada')
            end

            it 'raises for a required property set to nil with a string key' do
              expect { subject.public_send(method, indifferent('name' => nil)) }.to raise_error(
                ArgumentError, 'the property `name` is required for `Person`'
              )
            end

            it 'raises when a condition makes a property required' do
              subject.email = 'ada@example.org'
              subject.age = nil
              expect { subject.public_send(method, indifferent(email: nil)) }.to raise_error(
                ArgumentError, 'the property `email` is required without an age'
              )
              expect(subject.email).to eq('ada@example.org')
            end

            it 'accepts nil when the condition is not met' do
              subject.public_send(method, indifferent(email: nil))
              expect(subject.email).to be_nil
            end

            it 'accepts nil for a property that is not required' do
              subject.public_send(method, indifferent(age: nil))
              expect(subject.age).to be_nil
            end

            it 'raises for a property that is not declared' do
              expect { subject.public_send(method, indifferent(city: 'London')) }.to raise_error(
                NoMethodError, 'the property `city` is not defined for `Person`'
              )
              expect(subject.keys).to eq(%w[name age])
            end

            it 'coerces the values' do
              subject.public_send(method, indifferent(age: '37'))
              expect(subject.age).to eq(37)
            end

            it 'makes a nested hash indifferent' do
              subject.public_send(method, indifferent(name: { first: 'Ada' }))
              expect(subject.name['first']).to eq('Ada')
            end

            it 'accepts another Dash with indifferent access' do
              subject.public_send(method, dash_class.new(name: 'Grace', age: '37'))
              expect(subject.to_h).to eq('name' => 'Grace', 'age' => 37, 'email' => nil)
            end

            it 'raises the same error as for a plain hash' do
              expect { subject.public_send(method, name: nil) }.to raise_error(
                ArgumentError, 'the property `name` is required for `Person`'
              )
            end
          end
        end

        it 'keeps the pairs set before the one that raises' do
          expect { subject.update(indifferent(age: 37, name: nil)) }.to raise_error(ArgumentError)
          expect(subject.to_h).to eq('name' => 'Ada', 'age' => 37, 'email' => nil)
        end

        it 'checks every argument of merge!' do
          expect { subject.merge!(indifferent(age: 37), indifferent(name: nil)) }.to raise_error(
            ArgumentError, 'the property `name` is required for `Person`'
          )
          expect(subject.name).to eq('Ada')
        end

        it 'raises for a lazy Dash' do
          lazy_class = Class.new(dash_class) { include Hashie::Extensions::Dash::Lazy }
          dash = lazy_class.new(name: 'Ada', age: 36)
          expect { dash.update(indifferent(name: nil)) }.to raise_error(
            ArgumentError, 'the property `name` is required for `Person`'
          )
        end

        it 'raises for a required property of a Trash set to nil through its translation' do
          trash_class = Class.new(Hashie::Trash) do
            include extension

            property :total, from: :total_pages, required: true
          end
          trash = trash_class.new(total: 1)
          expect { trash.update(indifferent(total_pages: nil)) }.to raise_error(
            ArgumentError, /the property `total` is required/
          )
          expect(trash.to_h).to eq('total' => 1)
        end

        %i[update merge!].each do |method|
          it "returns the Dash from #{method} with a hash that has indifferent access" do
            expect(subject.public_send(method, indifferent(name: 'Grace'))).to equal(subject)
          end

          it "returns the Dash from #{method} with a plain hash" do
            expect(subject.public_send(method, name: 'Grace')).to equal(subject)
          end
        end

        it 'translates and transforms the keys of a Trash' do
          trash_class = Class.new(Hashie::Trash) do
            include extension

            property :total, from: :total_pages
            property :per_page, transform_with: lambda(&:to_i)
          end
          trash = trash_class.new
          trash.update(indifferent(total_pages: 2, per_page: '10'))
          expect(trash.to_h).to eq('total' => 2, 'per_page' => 10)
        end
      end
    end
  end

  describe '#replace' do
    extensions = {
      'Hashie::Extensions::IndifferentAccess' => Hashie::Extensions::IndifferentAccess,
      'Hashie::Extensions::Dash::IndifferentAccess' => described_class
    }

    extensions.each do |name, extension|
      context "with #{name}" do
        subject { dash_class.new(name: 'Ada', email: 'ada@example.org') }

        let(:dash_class) do
          Class.new(Hashie::Dash) do
            include extension

            def self.name
              'Person'
            end

            property :name, required: true
            property :email
            property :role, required: true, default: 'user'
            property :phone, required: -> { email.nil? }, message: 'is required without an email'
          end
        end

        let(:unchanged) { { 'name' => 'Ada', 'email' => 'ada@example.org', 'role' => 'user', 'phone' => nil } }

        [:email, 'email'].each do |key|
          it "raises when a required property is missing and the #{key.class.name.downcase} key is given" do
            expect { subject.replace(key => 'grace@example.org') }.to raise_error(
              ArgumentError, 'the property `name` is required for `Person`'
            )
            expect(subject.to_h).to eq(unchanged)
          end
        end

        [:name, 'name'].each do |key|
          it "replaces the values with the #{key.class.name.downcase} key" do
            expect(subject.replace(key => 'Grace', email: 'grace@example.org')).to equal(subject)
            expect(subject.to_h).to eq(unchanged.merge('name' => 'Grace', 'email' => 'grace@example.org'))
          end

          it "raises when the #{key.class.name.downcase} key is nil" do
            expect { subject.replace(key => nil, email: 'grace@example.org') }.to raise_error(
              ArgumentError, 'the property `name` is required for `Person`'
            )
            expect(subject.to_h).to eq(unchanged)
          end
        end

        it 'raises for an empty hash' do
          expect { subject.replace({}) }.to raise_error(ArgumentError, 'the property `name` is required for `Person`')
          expect(subject.to_h).to eq(unchanged)
        end

        it 'restores the default of a required property' do
          subject.role = 'admin'
          subject.replace(name: 'Grace', email: 'grace@example.org')
          expect(subject.role).to eq('user')
          expect(subject.keys).to all(be_a(String))
        end

        it 'prefers a given value over the default' do
          subject.replace('name' => 'Grace', 'email' => 'grace@example.org', 'role' => 'admin')
          expect(subject.role).to eq('admin')
        end

        it 'removes a property that is not given' do
          subject.replace(name: 'Grace', phone: '555-0100')
          expect(subject.key?(:email)).to be false
          expect(subject.phone).to eq('555-0100')
        end

        it 'raises with the custom message when a condition makes a property required' do
          expect { subject.replace(name: 'Grace') }.to raise_error(
            ArgumentError, 'the property `phone` is required without an email'
          )
          expect(subject.to_h).to eq(unchanged)
        end

        it 'leaves the Dash unchanged when a property is not declared' do
          expect { subject.replace(name: 'Grace', nickname: 'Amazing') }.to raise_error(
            NoMethodError, 'the property `nickname` is not defined for `Person`'
          )
          expect(subject.to_h).to eq(unchanged)
        end

        it 'accepts a hash that has indifferent access' do
          subject.replace(Hashie::Extensions::IndifferentAccess.inject({ name: 'Grace', email: nil, phone: '555-0100' }))
          expect(subject.to_h).to eq(unchanged.merge('name' => 'Grace', 'email' => nil, 'phone' => '555-0100'))
        end

        it 'raises for a hash that has indifferent access and no required property' do
          other = Hashie::Extensions::IndifferentAccess.inject({ email: 'grace@example.org' })
          expect { subject.replace(other) }.to raise_error(ArgumentError, 'the property `name` is required for `Person`')
          expect(subject.to_h).to eq(unchanged)
        end

        it 'makes a nested hash indifferent' do
          subject.replace(name: { first: 'Grace' }, email: 'grace@example.org')
          expect(subject.name['first']).to eq('Grace')
        end

        it 'raises for a Trash that is given no translated required property' do
          trash_class = Class.new(Hashie::Trash) do
            include extension

            property :first_name, from: :firstName, required: true
            property :email
          end
          trash = trash_class.new(firstName: 'Ada')
          expect { trash.replace(email: 'ada@example.org') }.to raise_error(
            ArgumentError, /the property `first_name` is required/
          )
          expect(trash.to_h).to eq('first_name' => 'Ada', 'email' => nil)
          expect(trash.replace('firstName' => 'Grace').to_h).to eq('first_name' => 'Grace', 'email' => nil)
        end
      end
    end

    it 'still replaces the pairs of a hash that is not a Dash' do
      hash = Hashie::Extensions::IndifferentAccess.inject({ name: 'Ada', age: 36 })
      expect(hash.replace(name: 'Grace')).to equal(hash)
      expect(hash).to eq('name' => 'Grace')
    end
  end

  describe '#to_h' do
    extensions = {
      'Hashie::Extensions::IndifferentAccess' => Hashie::Extensions::IndifferentAccess,
      'Hashie::Extensions::Dash::IndifferentAccess' => described_class
    }

    extensions.each do |name, extension|
      context "with #{name}" do
        let(:dash_class) do
          Class.new(Hashie::Dash) do
            include extension

            property :name
            property :age, default: 36
            property 'city'
          end
        end

        it 'returns each property once under a string key' do
          expect(dash_class.new(name: 'Ada').to_h).to eq('name' => 'Ada', 'age' => 36, 'city' => nil)
        end

        it 'returns the same hash for a value set with a string key' do
          expect(dash_class.new('name' => 'Ada').to_h).to eq('name' => 'Ada', 'age' => 36, 'city' => nil)
        end

        it 'includes properties that are not set' do
          expect(dash_class.new.to_h).to eq('name' => nil, 'age' => 36, 'city' => nil)
        end

        it 'includes a property declared with a string' do
          expect(dash_class.new(city: 'London').to_h).to eq('name' => nil, 'age' => 36, 'city' => 'London')
        end

        it 'prefers a set value over the default' do
          expect(dash_class.new(age: 37).to_h).to eq('name' => nil, 'age' => 37, 'city' => nil)
        end

        it 'returns nil for a property with a default that was set to nil' do
          dash = dash_class.new
          dash[:age] = nil
          expect(dash.to_h).to eq('name' => nil, 'age' => nil, 'city' => nil)
        end

        it 'returns a plain Hash' do
          hash = dash_class.new(name: 'Ada').to_h
          expect(hash).to be_instance_of(Hash)
          expect(hash).not_to respond_to(:indifferent_access?)
          expect(hash[:name]).to be_nil
        end

        it 'does not change the Dash' do
          dash = dash_class.new(name: 'Ada')
          dash.to_h
          expect(dash.keys).to eq(%w[name age])
        end

        it 'returns the properties of a subclass' do
          subclass = Class.new(dash_class) { property :email }
          expect(subclass.new(email: 'ada@example.org').to_h).to eq(
            'name' => nil, 'age' => 36, 'city' => nil, 'email' => 'ada@example.org'
          )
        end

        it 'returns a property declared after the extension is included' do
          dash_class.property :email
          expect(dash_class.new(email: 'ada@example.org').to_h).to include('email' => 'ada@example.org')
          expect(dash_class.new.to_h.keys).to eq(%w[name age city email])
        end

        it 'keeps a nested Dash as a value' do
          child = dash_class.new(name: 'Ada')
          parent = dash_class.new(name: child)
          expect(parent.to_h).to eq('name' => child, 'age' => 36, 'city' => nil)
          expect(parent.to_h['name'].to_h).to eq('name' => 'Ada', 'age' => 36, 'city' => nil)
        end

        it 'returns the properties of a Trash under string keys' do
          trash_class = Class.new(Hashie::Trash) do
            include extension

            property :name, from: :full_name
            property :age, default: 36
            property :city
          end
          expect(trash_class.new(full_name: 'Ada').to_h).to eq('name' => 'Ada', 'age' => 36, 'city' => nil)
          expect(trash_class.new('full_name' => 'Ada').to_h).to eq('name' => 'Ada', 'age' => 36, 'city' => nil)
        end

        it 'returns the properties of a subclass that includes the extension again' do
          subclass = Class.new(dash_class) do
            include extension

            property :email
          end
          expect(subclass.new(email: 'ada@example.org').to_h).to eq(
            'name' => nil, 'age' => 36, 'city' => nil, 'email' => 'ada@example.org'
          )
        end

        it 'keeps what a parent adds in its own to_h' do
          parent = Class.new(Hashie::Dash) do
            property :name

            def to_h
              super.merge(extra: 1)
            end
          end
          subclass = Class.new(parent) { include extension }
          expect(subclass.new(name: 'Ada').to_h).to eq('name' => 'Ada', 'extra' => 1)
        end

        context 'with Hashie::Extensions::Dash::Lazy' do
          orders = {
            'included first' => [Hashie::Extensions::Dash::Lazy, extension],
            'included last' => [extension, Hashie::Extensions::Dash::Lazy]
          }

          orders.each do |order, modules|
            context order do
              let(:lazy_class) do
                Class.new(Hashie::Dash) do
                  modules.each { |mod| include mod }

                  property :name
                  property :age
                end
              end

              it 'loads every property' do
                dash = lazy_class.new { |key| "lazy #{key}" }
                expect(dash.to_h).to eq('name' => 'lazy name', 'age' => 'lazy age')
              end

              it 'returns values given without a loader' do
                expect(lazy_class.new(name: 'Ada').to_h).to eq('name' => 'Ada', 'age' => nil)
              end
            end
          end
        end

        it 'keeps the keys that #to_hash returns' do
          expect(dash_class.new(name: 'Ada').to_hash).to eq('age' => 36, 'name' => 'Ada')
        end
      end
    end

    it 'returns string keys when the extension is included after the properties are declared' do
      dash_class = Class.new(Hashie::Dash) do
        property :name
        property :age, default: 36

        include Hashie::Extensions::IndifferentAccess
      end
      expect(dash_class.new(name: 'Ada').to_h).to eq('name' => 'Ada', 'age' => 36)
    end

    it 'returns string keys when a subclass includes the extension' do
      parent = Class.new(Hashie::Dash) { property :name }
      subclass = Class.new(parent) { include Hashie::Extensions::IndifferentAccess }
      expect(subclass.new(name: 'Ada').to_h).to eq('name' => 'Ada')
      expect(parent.new(name: 'Ada').to_h).to eq(name: 'Ada')
    end

    it 'leaves a Dash without the extension with symbol keys' do
      dash_class = Class.new(Hashie::Dash) { property :name }
      expect(dash_class.new(name: 'Ada').to_h).to eq(name: 'Ada')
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

  context 'when properties change after a lookup' do
    let(:klass) do
      Class.new(Hashie::Dash) do
        include Hashie::Extensions::Dash::IndifferentAccess

        property :name
      end
    end

    before { klass.property?('name') && klass.required?('name') }

    it 'finds a property that is defined later' do
      expect(klass.property?('age')).to be false

      klass.property :age

      expect(klass.property?('age')).to be true
      expect(klass.property?(:age)).to be true
      expect(klass.new('age' => 37)[:age]).to eq(37)
    end

    it 'finds that a property became required' do
      klass.property :name, required: true

      expect(klass.required?('name')).to be true
      expect { klass.new }.to raise_error(ArgumentError, /property `name` is required/)
    end

    it 'finds a property that the parent class defines later' do
      child = Class.new(klass)
      expect(child.property?('age')).to be false

      klass.property :age

      expect(child.property?('age')).to be true
    end

    it 'keeps the properties of a subclass apart' do
      child = Class.new(klass) { property :age }

      expect(child.property?('age')).to be true
      expect(klass.property?('age')).to be false
    end

    it 'finds a translation and a transformation that are defined later' do
      trash = Class.new(Hashie::Trash) do
        include Hashie::Extensions::Dash::IndifferentAccess

        property :id
      end
      expect(trash.translation_exists?('title')).to be false
      expect(trash.transformation_exists?('age')).to be false

      trash.property :name, from: :title
      trash.property :age, transform_with: lambda(&:to_i)

      expect(trash.translation_exists?('title')).to be true
      expect(trash.transformation_exists?('age')).to be true
      expect(trash.new('title' => 'Ada', 'age' => '37').to_h).to eq('id' => nil, 'name' => 'Ada', 'age' => 37)
    end
  end

  context 'when PropertyTranslation is included after IndifferentAccess' do
    let(:klass) do
      Class.new(Hashie::Dash) do
        include Hashie::Extensions::Dash::IndifferentAccess
        include Hashie::Extensions::Dash::PropertyTranslation

        property :name, from: :title
      end
    end

    it 'does not take the other form of a translated key for a property' do
      expect(klass.property?('title')).to be false
      expect { klass.new('title' => 'Ada') }.to raise_error(NoMethodError, /property `title` is not defined/)
    end
  end

  context 'when the class is frozen' do
    let(:klass) do
      Class.new(Hashie::Dash) do
        include Hashie::Extensions::Dash::IndifferentAccess

        property :name, required: true
      end.freeze
    end

    it 'finds its properties' do
      expect(klass.property?('name')).to be true
      expect(klass.required?('name')).to be true
      expect(klass.new('name' => 'Ada')[:name]).to eq('Ada')
    end
  end

  context 'without PropertyTranslation' do
    let(:klass) do
      Class.new(Hashie::Dash) do
        include Hashie::Extensions::Dash::IndifferentAccess

        property :name
      end
    end

    it 'has no translations and no transformations' do
      expect(klass.translation_exists?('name')).to be false
      expect(klass.transformation_exists?('name')).to be false
    end
  end
end
