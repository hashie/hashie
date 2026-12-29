# frozen_string_literal: true

require 'spec_helper'

describe Hashie::Extensions::IndifferentAccess do
  it 'reuses frozen symbol names without changing other key conversions' do
    expect(described_class.convert_key(:example)).to equal(:example.name)
    expect(described_class.convert_key(123)).to eq('123')
    key = Object.new
    def key.to_s
      'custom'
    end
    expect(described_class.convert_key(key)).to eq('custom')
  end

  class IndifferentHashWithMergeInitializer < Hash
    include Hashie::Extensions::MergeInitializer
    include Hashie::Extensions::IndifferentAccess

    class << self
      alias build new
    end
  end

  class IndifferentHashWithArrayInitializer < Hash
    include Hashie::Extensions::IndifferentAccess

    class << self
      alias build []
    end
  end

  class IndifferentHashWithTryConvertInitializer < Hash
    include Hashie::Extensions::IndifferentAccess

    class << self
      alias build try_convert
    end
  end

  class IndifferentHashWithDash < Hashie::Dash
    include Hashie::Extensions::Dash::IndifferentAccess

    property :foo
  end

  class IndifferentHashWithIgnoreUndeclaredAndPropertyTranslation < Hashie::Dash
    include Hashie::Extensions::IgnoreUndeclared
    include Hashie::Extensions::Dash::PropertyTranslation
    include Hashie::Extensions::IndifferentAccess

    property :foo, from: :bar
  end

  describe '#merge' do
    it 'indifferently merges in a hash' do
      indifferent_hash = Class.new(Hash) do
        include Hashie::Extensions::IndifferentAccess
      end.new

      merged_hash = indifferent_hash.merge(cat: 'meow')

      expect(merged_hash[:cat]).to eq('meow')
      expect(merged_hash['cat']).to eq('meow')
    end

    it 'injects the resulting new Hash with IndifferentAccess' do
      hash = IndifferentHashWithMergeInitializer.new(
        :cat => 'meow',
        'dog' => { name: 'Mango', sound: 'woof' }
      )

      dog = hash[:dog]
      merged = dog.merge(foo: 'bar')

      expect(merged[:foo]).to eq('bar')
      expect(merged['foo']).to eq('bar')
    end
  end

  describe '#merge!' do
    it 'indifferently merges in a hash' do
      indifferent_hash = Class.new(Hash) do
        include Hashie::Extensions::IndifferentAccess
      end.new

      indifferent_hash[:cat] = 'meow'

      expect(indifferent_hash[:cat]).to eq('meow')
      expect(indifferent_hash['cat']).to eq('meow')
    end

    it 'converts the result to be indifferent' do
      indifferent_hash = Class.new(Hash) do
        include Hashie::Extensions::IndifferentAccess
      end.new

      indifferent_hash.merge!(cat: 'meow')

      expect(indifferent_hash[:cat]).to eq('meow')
      expect(indifferent_hash['cat']).to eq('meow')
    end
  end

  describe '#merge and #merge! of a few keys' do
    let(:klass) do
      Class.new(Hash) do
        include Hashie::Extensions::MergeInitializer
        include Hashie::Extensions::IndifferentAccess
      end
    end
    let(:indifferent_hash) { klass.new(name: 'Ada', age: 36, owner: { login: 'ada' }) }
    let(:hash_like) { Struct.new(:to_hash).new({ age: 37 }) }

    %i[merge merge!].each do |method|
      describe "##{method}" do
        it 'converts the merged keys and nested hashes, keeping key order' do
          merged = indifferent_hash.public_send(method, { age: 37, city: 'London' }, 'pet' => { kind: 'cat' })

          expect(merged.keys).to eq(%w[name age owner city pet])
          expect(merged[:age]).to eq(37)
          expect(merged['pet'][:kind]).to eq('cat')
          expect(merged['pet']).to be_indifferent_access
        end

        it 'merges an object that converts to a Hash' do
          expect(indifferent_hash.public_send(method, hash_like)['age']).to eq(37)
        end

        it 'resolves conflicts with a block' do
          merged = indifferent_hash.public_send(method, 'age' => 1) { |_key, old, new| old + new }

          expect(merged['age']).to eq(37)
          expect(merged.keys).to eq(%w[name age owner])
        end

        it 'resolves conflicts with a block for Symbol keys' do
          yielded = []
          merged = indifferent_hash.public_send(method, { age: 1, city: 'London' }, age: 2) do |key, old, new|
            yielded << key
            old + new
          end

          expect(merged['age']).to eq(39)
          expect(merged['city']).to eq('London')
          expect(yielded).to eq(%w[age age])
        end

        it 'converts the nested hashes when resolving conflicts with a block' do
          merged = indifferent_hash.public_send(method, owner: { id: 1 }) { |_key, _old, new| new }

          expect(merged['owner'][:id]).to eq(1)
          expect(merged['owner']).to be_indifferent_access
        end

        it 'converts a hash that the block returns when merging an indifferent hash' do
          other = described_class.inject('owner' => 'Grace')
          merged = indifferent_hash.public_send(method, other) { |_key, _old, new| { name: new } }

          expect(merged['owner'][:name]).to eq('Grace')
          expect(merged['owner']).to be_indifferent_access
        end

        it 'resolves conflicts with a block when merging an indifferent hash' do
          other = described_class.inject('age' => 1, 'city' => 'London')
          merged = indifferent_hash.public_send(method, other) { |_key, old, new| old + new }

          expect(merged['age']).to eq(37)
          expect(merged['city']).to eq('London')
        end

        it 'merges an object that converts to a Hash with a block' do
          merged = indifferent_hash.public_send(method, hash_like) { |_key, old, new| old + new }

          expect(merged['age']).to eq(73)
        end

        it 'raises for an argument that does not convert to a Hash' do
          expect { indifferent_hash.public_send(method, 1) }
            .to raise_error(TypeError, 'no implicit conversion of Integer into Hash')
          expect { indifferent_hash.public_send(method, nil) }
            .to raise_error(TypeError, 'no implicit conversion of nil into Hash')
        end

        it 'goes through an overridden indifferent_update' do
          klass.class_eval do
            def indifferent_update(other_hash)
              super(other_hash.merge(updated: true))
            end
          end

          expect(indifferent_hash.public_send(method, age: 37)['updated']).to be(true)
        end

        it 'leaves the other keys alone' do
          owner = indifferent_hash['owner']
          expect(indifferent_hash).not_to receive(:convert!)

          expect(indifferent_hash.public_send(method, age: 37)['owner']).to equal(owner)
        end
      end
    end

    it 'merges in place' do
      expect(indifferent_hash.merge!(age: 37)).to equal(indifferent_hash)
      expect(indifferent_hash['age']).to eq(37)
    end

    it 'merges into a copy' do
      merged = indifferent_hash.merge(age: 37)

      expect(merged).not_to equal(indifferent_hash)
      expect(indifferent_hash['age']).to eq(36)
    end
  end

  describe '.inject' do
    it 'injects indifferent access into a duplicate of the hash, leaving the original untouched' do
      hash = { cat: 'meow' }

      indifferent = described_class.inject(hash)

      expect(indifferent[:cat]).to eq('meow')
      expect(indifferent['cat']).to eq('meow')
      expect(hash).not_to respond_to(:regular_writer)
    end
  end

  describe '#to_hash' do
    let(:indifferent_hash) { Class.new(Hash) { include Hashie::Extensions::IndifferentAccess } }

    it 'returns a normal hash without indifference' do
      indifferent = indifferent_hash.new
      indifferent['cat'] = 'meow'

      subject = indifferent.to_hash

      expect(subject['cat']).to eq 'meow'
      expect(subject[:cat]).to be_nil
    end

    it 'maintains the #default_proc when set' do
      indifferent = indifferent_hash.new { |_hash, key| "Nothing here: #{key}" }

      subject = indifferent.to_hash

      expect(subject['babble']).to eq 'Nothing here: babble'
    end

    it 'maintains the #default when set' do
      indifferent = indifferent_hash.new(0)

      subject = indifferent.to_hash

      expect(subject['babble']).to eq 0
    end
  end

  describe 'when included in dash' do
    subject { IndifferentHashWithDash.new(params) }

    let(:params) { { foo: 'bar' } }

    it 'initialize with a symbol' do
      expect(subject.foo).to eq params[:foo]
    end

    it 'converts properties to indifferent keys with #to_h' do
      expect(subject.to_h['foo']).to eq params[:foo]
      expect(subject.to_hash['foo']).to eq params[:foo]
    end
  end

  describe 'when overriding indifferent methods' do
    let(:indifferent_hash) do
      Class.new(Hash) do
        include Hashie::Extensions::IndifferentAccess

        ALIASES = { cat: :grumpy }.freeze

        # Override writer to maintain alias of the given key
        def indifferent_writer(key, value)
          indifferent_value = indifferent_value(value)

          regular_writer convert_key(key),          indifferent_value
          regular_writer convert_key(ALIASES[key]), indifferent_value
        end
        alias_method :[]=, :indifferent_writer
      end.new
    end

    it '#indifferent_writer' do
      indifferent_hash[:cat] = 'meow'

      expect(indifferent_hash[:cat]).to eq('meow')
      expect(indifferent_hash['cat']).to eq('meow')

      expect(indifferent_hash[:grumpy]).to eq('meow')
      expect(indifferent_hash['grumpy']).to eq('meow')
    end

    it '#merge' do
      merged_hash = indifferent_hash.merge(cat: 'meow')

      expect(merged_hash[:cat]).to eq('meow')
      expect(merged_hash['cat']).to eq('meow')

      expect(merged_hash[:grumpy]).to eq('meow')
      expect(merged_hash['grumpy']).to eq('meow')
    end
  end

  describe 'when translating properties and ignoring undeclared' do
    subject { IndifferentHashWithIgnoreUndeclaredAndPropertyTranslation.new(params) }

    let(:value) { 'baz' }

    context 'and the hash keys are strings' do
      let(:params) { { 'bar' => value } }

      it 'sets the property' do
        expect(subject[:foo]).to eq value
      end
    end

    context 'and the hash keys are symbols' do
      let(:params) { { bar: 'baz' } }

      it 'sets the property' do
        expect(subject[:foo]).to eq value
      end
    end

    context 'and there are undeclared keys' do
      let(:params) { { 'bar' => 'baz', 'fail' => false } }

      it 'sets the property' do
        expect(subject[:foo]).to eq value
      end
    end
  end

  shared_examples_for 'hash with indifferent access' do
    it 'is able to access via string or symbol' do
      h = subject.build(abc: 123)
      expect(h[:abc]).to eq 123
      expect(h['abc']).to eq 123
    end

    describe '#values_at' do
      it 'indifferently finds values' do
        h = subject.build(:foo => 'bar', 'baz' => 'qux')
        expect(h.values_at('foo', :baz)).to eq %w[bar qux]
      end

      it 'returns the same instance of the hash that was set' do
        hash = {}
        h = subject.build(foo: hash)
        expect(h.values_at(:foo)[0]).to be(hash)
      end

      it 'returns the same instance of the array that was set' do
        array = []
        h = subject.build(foo: array)
        expect(h.values_at(:foo)[0]).to be(array)
      end

      it 'returns the same instance of the string that was set' do
        str = 'my string'
        h = subject.build(foo: str)
        expect(h.values_at(:foo)[0]).to be(str)
      end

      it 'returns the same instance of the object that was set' do
        object = Object.new
        h = subject.build(foo: object)
        expect(h.values_at(:foo)[0]).to be(object)
      end
    end

    describe '#fetch_values' do
      it 'indifferently finds values' do
        h = subject.build(:foo => 'bar', 'baz' => 'qux')
        expect(h.fetch_values('foo', :baz)).to eq %w[bar qux]
      end

      it 'calls the block for a missing key' do
        h = subject.build(foo: 'bar')
        expect(h.fetch_values(:foo, :baz) { 'missing' }).to eq %w[bar missing]
      end
    end

    describe '#fetch' do
      it 'works like normal fetch, but indifferent' do
        h = subject.build(foo: 'bar')
        expect(h.fetch(:foo)).to eq h.fetch('foo')
        expect(h.fetch(:foo)).to eq 'bar'
      end

      it 'returns the same instance of the hash that was set' do
        hash = {}
        h = subject.build(foo: hash)
        expect(h.fetch(:foo)).to be(hash)
      end

      it 'returns the same instance of the array that was set' do
        array = []
        h = subject.build(foo: array)
        expect(h.fetch(:foo)).to be(array)
      end

      it 'returns the same instance of the string that was set' do
        str = 'my string'
        h = subject.build(foo: str)
        expect(h.fetch(:foo)).to be(str)
      end

      it 'returns the same instance of the object that was set' do
        object = Object.new
        h = subject.build(foo: object)
        expect(h.fetch(:foo)).to be(object)
      end

      it 'yields with key name if key does not exists' do
        h = subject.build(a: 0)
        expect(h.fetch(:foo) { |key| ['default for', key] }).to eq ['default for', 'foo']
      end
    end

    describe '#delete' do
      it 'deletes indifferently' do
        h = subject.build(:foo => 'bar', 'baz' => 'qux')
        h.delete('foo')
        h.delete(:baz)
        expect(h).to be_empty
      end
    end

    describe '#key?' do
      let(:h) { subject.build(foo: 'bar') }

      it 'finds it indifferently' do
        expect(h).to be_key(:foo)
        expect(h).to be_key('foo')
      end

      %w[include? member? has_key?].each do |key_alias|
        it "is aliased as #{key_alias}" do
          expect(h.send(key_alias.to_sym, :foo)).to be(true)
          expect(h.send(key_alias.to_sym, 'foo')).to be(true)
        end
      end
    end

    describe '#update' do
      let(:h) { subject.build(foo: 'bar') }

      it 'allows keys to be indifferent still' do
        h.update(baz: 'qux')
        expect(h['foo']).to eq 'bar'
        expect(h['baz']).to eq 'qux'
      end

      it 'recursively injects indifference into sub-hashes' do
        h.update(baz: { qux: 'abc' })
        expect(h['baz']['qux']).to eq 'abc'
      end

      it 'does not change the ancestors of the injected object class' do
        h.update(baz: { qux: 'abc' })
        expect({}).not_to respond_to(:indifferent_access?)
      end

      it 'returns the receiver for a plain hash' do
        expect(h.update(baz: 'qux')).to equal(h)
      end

      it 'returns the receiver for a hash that has indifferent access' do
        expect(h.update(subject.build(baz: 'qux'))).to equal(h)
      end

      it 'copies a hash that has indifferent access with the regular update' do
        other = subject.build(baz: 'qux')
        expect(h).to receive(:regular_update).with(other).and_call_original
        expect(h.update(other)).to equal(h)
        expect(h['foo']).to eq 'bar'
        expect(h[:baz]).to eq 'qux'
      end

      it 'updates from several hashes' do
        h.update({ baz: 'qux' }, 'foo' => 'baz')
        expect(h[:foo]).to eq 'baz'
        expect(h[:baz]).to eq 'qux'
      end

      it 'resolves conflicts with a block, whatever the key type' do
        h.update({ foo: '-1' }, 'foo' => '-2') { |_key, old, new| old + new }
        expect(h[:foo]).to eq 'bar-1-2'
      end

      it 'does not go through a merge! defined by the class' do
        klass = Class.new(Hash) do
          def merge!(other_hash)
            update(other_hash)
          end

          include Hashie::Extensions::IndifferentAccess
        end

        expect(klass.new.merge!(foo: 'bar')).to eq('foo' => 'bar')
      end

      it 'resolves conflicts with a block when updating from an indifferent hash' do
        h.update(subject.build(foo: '-1')) { |_key, old, new| old + new }
        expect(h[:foo]).to eq 'bar-1'
      end

      it 'converts a hash that the block returns when updating from an indifferent hash' do
        h.update(subject.build(foo: 'baz')) { |_key, _old, new| { name: new } }
        expect(h[:foo][:name]).to eq 'baz'
        expect(h[:foo]).to be_indifferent_access
      end

      it 'does not call the block for a key it does not have' do
        h.update(subject.build(baz: 'qux')) { raise 'not called' }
        expect(h[:baz]).to eq 'qux'
      end
    end

    describe '#replace' do
      let(:h) { subject.build(foo: 'bar').replace(bar: 'baz', hi: 'bye') }

      it 'returns self' do
        expect(h).to be_a(subject)
      end

      it 'removes old keys' do
        [:foo, 'foo'].each do |k|
          expect(h[k]).to be_nil
          expect(h).not_to be_key(k)
        end
      end

      it 'creates new keys with indifferent access' do
        [:bar, 'bar', :hi, 'hi'].each { |k| expect(h).to be_key(k) }
        expect(h[:bar]).to eq 'baz'
        expect(h['bar']).to eq 'baz'
        expect(h[:hi]).to eq 'bye'
        expect(h['hi']).to eq 'bye'
      end
    end

    describe '#try_convert' do
      describe 'with conversion' do
        let(:h) { subject.try_convert(foo: 'bar') }

        it 'is a subject' do
          expect(h).to be_a(subject)
        end
      end

      describe 'without conversion' do
        let(:h) { subject.try_convert('{ :foo => bar }') }

        it 'is nil' do
          expect(h).to be_nil
        end
      end
    end

    describe '#slice' do
      let(:h) { subject.build(foo: 'bar', baz: 'qux') }

      it 'indifferently slices the hash' do
        sliced_h = { 'foo' => 'bar' }
        expect(h.slice('foo')).to eq sliced_h
        expect(h.slice(:foo)).to eq sliced_h
      end
    end

    describe '#except' do
      let(:h) { subject.build(foo: 'bar', baz: 'qux') }

      it 'indifferently excepts keys from the hash' do
        sliced_h = { 'baz' => 'qux' }
        expect(h.except('foo')).to eq sliced_h
        expect(h.except(:foo)).to eq sliced_h
      end
    end
  end

  describe 'with merge initializer' do
    subject { IndifferentHashWithMergeInitializer }

    it_behaves_like 'hash with indifferent access'
  end

  describe 'with array initializer' do
    subject { IndifferentHashWithArrayInitializer }

    it_behaves_like 'hash with indifferent access'
  end

  describe 'with try convert initializer' do
    subject { IndifferentHashWithTryConvertInitializer }

    it_behaves_like 'hash with indifferent access'
  end

  it 'finds a pair with assoc by either key type' do
    hash = described_class.inject(a: 1)

    expect(hash.assoc(:a)).to eq(['a', 1])
    expect(hash.assoc('a')).to eq(['a', 1])
  end

  it 'returns nil from assoc for a missing key' do
    hash = described_class.inject(a: 1)

    expect(hash.assoc(:b)).to be_nil
    expect(hash.assoc('b')).to be_nil
  end
end
