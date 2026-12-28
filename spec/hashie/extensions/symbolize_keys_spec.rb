# frozen_string_literal: true

require 'spec_helper'
require 'support/module_context'

def invoke_symbolize(method)
  if subject == object
    subject.public_send(method)
  else
    subject.public_send(method, object)
  end
end

shared_examples 'symbolize_keys!' do
  it 'converts keys to symbols' do
    object['abc'] = 'abc'
    object['def'] = 'def'
    invoke_symbolize :symbolize_keys!
    expect((object.keys & %i[abc def]).size).to eq 2
  end

  it 'converts nested instances of the same class' do
    object['ab'] = dummy_class.new
    object['ab']['cd'] = dummy_class.new
    object['ab']['cd']['ef'] = 'abcdef'
    invoke_symbolize :symbolize_keys!
    expect(object).to eq(ab: { cd: { ef: 'abcdef' } })
  end

  it 'converts nested hashes' do
    object['ab'] = { 'cd' => { 'ef' => 'abcdef' } }
    invoke_symbolize :symbolize_keys!
    expect(object).to eq(ab: { cd: { ef: 'abcdef' } })
  end

  it 'performs deep conversion within nested arrays' do
    object['ab'] = []
    object['ab'] << dummy_class.new
    object['ab'] << dummy_class.new
    object['ab'][0]['cd'] = 'abcd'
    object['ab'][1]['ef'] = 'abef'
    new_object = invoke_symbolize :symbolize_keys
    expect(new_object).to eq(ab: [{ cd: 'abcd' }, { ef: 'abef' }])
  end
end

shared_examples 'symbolize_keys' do
  it 'converts keys to symbols' do
    object['abc'] = 'def'
    copy = invoke_symbolize :symbolize_keys
    expect(copy[:abc]).to eq 'def'
  end

  it 'does not alter the original' do
    object['abc'] = 'def'
    copy = invoke_symbolize :symbolize_keys
    expect(object.keys).to eq ['abc']
    expect(copy.keys).to eq [:abc]
  end

  it 'does not alter nested hashes and arrays of the original' do
    object.merge!('a' => [{ 'b' => 1 }], 'c' => { 'd' => 2 })
    copy = invoke_symbolize :symbolize_keys
    expect(copy).to eq(a: [{ b: 1 }], c: { d: 2 })
    expect(object).to eq('a' => [{ 'b' => 1 }], 'c' => { 'd' => 2 })
    object.values.flatten.each { |hash| expect(hash).not_to be_a(Hashie::Extensions::SymbolizeKeys) }
  end
end

describe Hashie::Extensions::SymbolizeKeys do
  include_context 'included hash module'
  let(:object) { subject }

  describe '#symbolize_keys!' do
    let(:object) { subject }

    it_behaves_like 'symbolize_keys!'

    it 'returns itself' do
      expect(subject.symbolize_keys!).to eq subject
    end
  end

  describe '#symbolize_keys' do
    it_behaves_like 'symbolize_keys'
  end

  context 'class methods' do
    subject { described_class }

    let(:object) { {} }

    describe '.symbolize_keys' do
      it_behaves_like 'symbolize_keys'
    end

    describe '.symbolize_keys!' do
      it_behaves_like 'symbolize_keys!'

      it 'extends a plain Hash with the module' do
        expect(subject.symbolize_keys!({})).to be_a(described_class)
      end

      it 'does not extend a Hash whose class already defines symbolize_keys!' do
        klass = Class.new(Hash) { def symbolize_keys!; end }
        hash = subject.symbolize_keys!(klass['a', 1])
        expect(hash).not_to be_a(described_class)
        expect(hash).to eq(a: 1)
      end

      it 'makes symbolize_keys! a real method on a nested Mash' do
        mash = Hashie::Mash.new('b' => 1)
        subject.symbolize_keys!('a' => mash)
        expect(mash.symbolize_keys!).to equal(mash)
      end
    end
  end

  context 'singleton methods' do
    subject { Hash }

    let(:object) do
      subject.new.merge('a' => 1, 'b' => { 'c' => 2 }, 1 => 'numeric key')
             .extend(described_class)
    end
    let(:expected_hash) { { a: 1, b: { c: 2 }, 1 => 'numeric key' } }

    describe '.symbolize_keys' do
      it 'does not raise error' do
        expect { object.symbolize_keys }.not_to raise_error
      end

      it 'produces expected symbolized hash' do
        expect(object.symbolize_keys).to eq(expected_hash)
      end
    end

    describe '.symbolize_keys!' do
      it 'does not raise error' do
        expect { object.symbolize_keys! }.not_to raise_error
      end

      it 'produces expected symbolized hash' do
        expect(object.symbolize_keys!).to eq(expected_hash)
      end
    end
  end
end

describe Hashie do
  subject { described_class }

  let(:dummy_class) { Class.new(Hash) { include Hashie::Extensions::StringifyKeys } }
  let(:object) { {} }

  describe '.symbolize_keys' do
    it_behaves_like 'symbolize_keys'
  end

  describe '.symbolize_keys!' do
    it_behaves_like 'symbolize_keys!'
  end
end
