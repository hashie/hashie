# frozen_string_literal: true

require 'spec_helper'

describe Hashie::Extensions::MethodReader do
  class ReaderHash < Hash
    include Hashie::Extensions::MethodReader

    def initialize(hash = {})
      update(hash)
    end
  end

  subject { ReaderHash }

  it 'reads string keys from the method' do
    expect(subject.new('awesome' => 'sauce').awesome).to eq 'sauce'
  end

  it 'reads symbol keys from the method' do
    expect(subject.new(awesome: 'sauce').awesome).to eq 'sauce'
  end

  it 'reads nil and false values out properly' do
    h = subject.new(nil: nil, false: false) # rubocop:disable Lint/BooleanSymbol
    expect(h.nil).to be_nil
    expect(h.false).to be false
  end

  it 'raises a NoMethodError for undefined keys' do
    expect { subject.new.awesome }.to raise_error(NoMethodError)
  end

  it 'returns false for undefined keys if key with question has been called' do
    expect(subject.new.awesome?).to be false
  end

  it 'returns true for defined keys if key with question has been called' do
    expect(subject.new(awesome: 'sauce').awesome?).to be true
  end

  describe '#respond_to?' do
    it 'is true for string keys' do
      expect(subject.new('awesome' => 'sauce')).to respond_to(:awesome)
    end

    it 'is true for symbol keys' do
      expect(subject.new(awesome: 'sauce')).to respond_to(:awesome)
    end

    it 'is false for non-keys' do
      expect(subject.new).not_to respond_to(:awesome)
    end
  end
end

describe Hashie::Extensions::MethodWriter do
  class WriterHash < Hash
    include Hashie::Extensions::MethodWriter
  end

  subject { WriterHash.new }

  it 'writes from a method call' do
    subject.awesome = 'sauce'
    expect(subject['awesome']).to eq 'sauce'
  end

  it 'converts the key using the #convert_key method' do
    allow(subject).to receive(:convert_key).and_return(:awesome)
    subject.awesome = 'sauce'
    expect(subject[:awesome]).to eq 'sauce'
  end

  it 'raises NoMethodError on non equals-ending methods' do
    expect { subject.awesome }.to raise_error(NoMethodError)
  end

  it '#respond_to? correctly' do
    expect(subject).to respond_to(:abc=)
    expect(subject).not_to respond_to(:abc)
  end
end

describe Hashie::Extensions::MethodQuery do
  class QueryHash < Hash
    include Hashie::Extensions::MethodQuery

    def initialize(hash = {})
      update(hash)
    end
  end

  subject { QueryHash }

  it 'is true for non-nil string key values' do
    expect(subject.new('abc' => 123).abc?).to be true
  end

  it 'is true for non-nil symbol key values' do
    expect(subject.new(abc: 123).abc?).to be true
  end

  it 'is false for false key values' do
    expect(subject.new(abc: false).abc?).to be false
  end

  it 'is false for nil key values' do
    expect(subject.new(abc: nil).abc?).to be false
  end

  it 'raises a NoMethodError for non-set keys' do
    expect { subject.new.abc? }.to raise_error(NoMethodError)
  end

  it 'raises a NoMethodError for methods that are not query methods' do
    expect { subject.new(abc: 123).xyz }.to raise_error(NoMethodError)
  end

  it '#respond_to? for existing string keys' do
    expect(subject.new('abc' => 'def')).to respond_to('abc?')
  end

  it '#respond_to? for existing symbol keys' do
    expect(subject.new(abc: 'def')).to respond_to(:abc?)
  end

  it 'does not #respond_to? for non-existent keys' do
    expect(subject.new).not_to respond_to('abc?')
  end
end

describe Hashie::Extensions::MethodAccess do
  it 'includes all of the other method mixins' do
    klass = Class.new(Hash)
    klass.send :include, described_class

    included_modules = klass.ancestors & [
      Hashie::Extensions::MethodReader,
      Hashie::Extensions::MethodWriter,
      Hashie::Extensions::MethodQuery
    ]

    expect(included_modules.size).to eq 3
  end
end

describe Hashie::Extensions::MethodAccess, '#method_missing' do
  subject { klass.new }

  let(:klass) { Class.new(Hash) { include Hashie::Extensions::MethodAccess } }

  it 'raises NoMethodError with the name of the missing method' do
    expect { subject.missing }.to raise_error(NoMethodError) { |error| expect(error.name).to eq(:missing) }
    expect { subject.missing(1, 2) }.to raise_error(NoMethodError) { |error| expect(error.name).to eq(:missing) }
  end

  it 'writes a key that ends with an equals sign' do
    subject.public_send(:'name==', 'Ada')

    expect(subject).to eq('name=' => 'Ada')
  end

  it 'takes a String for the method name' do
    subject['name'] = 'Ada'

    expect(subject.respond_to?('name')).to be true
    expect(subject.respond_to?('name?')).to be true
    expect(subject.respond_to?('name=')).to be true
    expect(subject.method_missing('name')).to eq('Ada')
    expect(subject.method_missing('name?')).to be true
    expect(subject.method_missing('age=', 37)).to eq(37)
  end
end

describe Hashie::Extensions::MethodOverridingWriter do
  class OverridingHash < Hash
    include Hashie::Extensions::MethodOverridingWriter
  end

  subject { OverridingHash.new }

  it 'writes from a method call' do
    subject.awesome = 'sauce'
    expect(subject['awesome']).to eq 'sauce'
  end

  it 'converts the key using the #convert_key method' do
    allow(subject).to receive(:convert_key).and_return(:awesome)
    subject.awesome = 'sauce'
    expect(subject[:awesome]).to eq 'sauce'
  end

  it 'raises NoMethodError on non equals-ending methods' do
    expect { subject.awesome }.to raise_error(NoMethodError)
  end

  it '#respond_to_missing? correctly' do
    expect(subject).to respond_to(:abc=)
    expect(subject).not_to respond_to(:abc)
    expect(subject.method(:abc=)).not_to be_nil
  end

  context 'when writing a Hash method' do
    before { subject.zip = 'a-dee-doo-dah' }

    it 'overrides the original method' do
      expect(subject.zip).to eq 'a-dee-doo-dah'
    end

    it 'aliases the method with two leading underscores' do
      expect(subject.__zip).to eq [[%w[zip a-dee-doo-dah]]]
    end

    it 'does not re-alias when overriding an already overridden method' do
      subject.zip = 'test'
      expect(subject.zip).to eq 'test'
      expect(subject.__zip).to eq [[%w[zip test]]]
    end
  end
end

describe Hashie::Extensions::MethodAccessWithOverride do
  it 'includes all of the other method mixins' do
    mod_list = [
      Hashie::Extensions::MethodReader,
      Hashie::Extensions::MethodOverridingWriter,
      Hashie::Extensions::MethodQuery,
      Hashie::Extensions::MethodOverridingInitializer
    ]

    klass = Class.new(Hash)
    klass.send :include, described_class

    expect((klass.ancestors & mod_list).size).to eq 4
  end

  context 'when included in a Mash subclass', :exclusive do
    subject(:mash) { mash_class.new }

    include_context 'with a logger'

    let(:mash_class) do
      Class.new(Hashie::Mash) do
        include Hashie::Extensions::MethodAccessWithOverride
      end
    end

    it 'duplicates an empty Mash' do
      expect(mash.dup).to be_an_instance_of(mash_class)
      expect(mash.dup.default).to be_nil
    end

    it 'duplicates stored values and overridden methods' do
      source = mash_class.new('zip' => 'stored value', 'nested' => { 'answer' => 42 })

      copy = source.dup

      expect(copy).to be_an_instance_of(mash_class)
      expect(copy).not_to equal(source)
      expect(copy.zip).to eq source.zip
      expect(copy.__zip).to eq source.__zip
      copy.nested.answer = 43
      expect(source.nested.answer).to eq 42
    end

    [false, :fallback].each do |default|
      it "preserves #{default.inspect} as the default when duplicated" do
        mash.default = default

        copy = mash.dup

        expect(copy.default).to eq default
        expect(copy['missing']).to eq default
      end
    end

    it 'preserves the default proc and applies it to the copy' do
      mash.default_proc = proc { |hash, key| hash[key] = [] }

      copy = mash.dup

      expect(copy.default_proc).to equal(mash.default_proc)
      expect(copy['missing']).to eq []
      expect(mash).not_to have_key('missing')
    end

    it 'copies a default proc without invoking it and preserves its errors' do
      mash.default_proc = proc { raise 'default proc failure' }

      copy = mash.dup

      expect { copy['missing'] }.to raise_error(RuntimeError, 'default proc failure')
    end

    [nil, false].each do |default|
      it "uses a default block with a #{default.inspect} default argument" do
        block = proc { |hash, key| hash[key] = [] }

        initialized = mash_class.new({}, default, &block)

        expect(initialized.default_proc).to equal(block)
        expect(initialized['missing']).to eq []
      end
    end

    it 'rejects a truthy default argument combined with a default block' do
      expect { mash_class.new({}, :fallback) { [] } }.to raise_error(ArgumentError)
    end

    it 'keeps the native default when the default method is overridden' do
      source = mash_class.new('default' => 'stored value')

      copy = source.dup

      expect(copy.default).to eq 'stored value'
      expect(copy.__default).to eq source.__default
    end

    it 'keeps a native default value when the default method is overridden' do
      source = mash_class.new('default' => 'stored value')
      source.default = :fallback

      copy = source.dup

      expect(copy.default).to eq source.default
      expect(copy.__default).to eq :fallback
    end

    it 'keeps a default proc when the default method is overridden' do
      source = mash_class.new('default' => 'stored value')
      source.default_proc = proc { |hash, key| hash[key] = [] }

      copy = source.dup

      expect(copy.default).to eq source.default
      expect(copy.__default).to be_nil
      expect(copy.default_proc).to equal(source.default_proc)
    end
  end
end

describe Hashie::Extensions::MethodOverridingInitializer do
  class OverridingHash < Hash
    include Hashie::Extensions::MethodOverridingInitializer
  end

  context 'when the key is a string' do
    subject { OverridingHash.new('zip' => 'a-dee-doo-dah') }

    it 'overrides the original method' do
      expect(subject.zip).to eq 'a-dee-doo-dah'
    end

    it 'aliases the method with two leading underscores' do
      expect(subject.__zip).to eq [[%w[zip a-dee-doo-dah]]]
    end
  end

  context 'when the key is a symbol' do
    subject { OverridingHash.new(zip: 'a-dee-doo-dah') }

    it 'overrides the original method' do
      expect(subject.zip).to eq 'a-dee-doo-dah'
    end

    it 'aliases the method with two leading underscores' do
      expect(subject.__zip).to eq [[%w[zip a-dee-doo-dah]]]
    end
  end

  context 'when a key replaces a method that the checks use' do
    subject { OverridingHash.new('methods' => 1, 'class' => 2, 'singleton_methods' => 3, 'zip' => 4) }

    it 'overrides each method' do
      expect(subject.methods).to eq 1
      expect(subject.class).to eq 2
      expect(subject.singleton_methods).to eq 3
      expect(subject.zip).to eq 4
    end

    it 'aliases the keys that follow' do
      expect(subject.__zip).to eq [[['methods', 1]], [['class', 2]], [['singleton_methods', 3]], [['zip', 4]]]
    end
  end

  context 'when the key is a protected method' do
    subject { klass.new('guarded' => 'stored') }

    let(:klass) do
      Class.new(Hash) do
        include Hashie::Extensions::MethodOverridingInitializer

        protected

        def guarded
          'original'
        end
      end
    end

    it 'overrides the original method' do
      expect(subject.guarded).to eq 'stored'
    end
  end

  context 'when the key is a method of a module that extends the object' do
    subject { OverridingHash.new.extend(Module.new { def extended = 'original' }) }

    before { subject.extend(Hashie::Extensions::MethodOverridingWriter) }

    it 'overrides the method once and keeps the alias' do
      subject.extended = 'first'
      subject.extended = 'second'

      expect(subject.extended).to eq 'second'
      expect(subject.__extended).to eq 'original'
    end
  end

  context 'when the key is not a method' do
    subject { OverridingHash.new('' => 1, 'two words' => 2, "\xff" => 3) }

    it 'stores the key without a singleton method' do
      expect(subject).to eq('' => 1, 'two words' => 2, "\xff" => 3)
      expect(subject.singleton_methods).to be_empty
    end
  end
end
