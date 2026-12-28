# frozen_string_literal: true

require 'spec_helper'
require 'support/module_context'

def invoke_stringify(method)
  if subject == object
    subject.public_send(method)
  else
    subject.public_send(method, object)
  end
end

shared_examples 'stringify_keys!' do
  it 'converts keys to strings' do
    object[:abc] = 'abc'
    object[123] = '123'
    invoke_stringify :stringify_keys!
    expect((object.keys & %w[abc 123]).size).to eq 2
  end

  it 'converts nested instances of the same class' do
    object[:ab] = dummy_class.new
    object[:ab][:cd] = dummy_class.new
    object[:ab][:cd][:ef] = 'abcdef'
    invoke_stringify :stringify_keys!
    expect(object).to eq('ab' => { 'cd' => { 'ef' => 'abcdef' } })
  end

  it 'converts nested hashes' do
    object[:ab] = { cd: { ef: 'abcdef' } }
    invoke_stringify :stringify_keys!
    expect(object).to eq('ab' => { 'cd' => { 'ef' => 'abcdef' } })
  end

  it 'converts nested arrays' do
    object[:ab] = []
    object[:ab] << dummy_class.new
    object[:ab] << dummy_class.new
    object[:ab][0][:cd] = 'abcd'
    object[:ab][1][:ef] = 'abef'
    invoke_stringify :stringify_keys!
    expect(object).to eq('ab' => [{ 'cd' => 'abcd' }, { 'ef' => 'abef' }])
  end
end

shared_examples 'stringify_keys' do
  it 'converts keys to strings' do
    object[:abc] = 'def'
    copy = invoke_stringify :stringify_keys
    expect(copy['abc']).to eq 'def'
  end

  it 'does not alter the original' do
    object[:abc] = 'def'
    copy = invoke_stringify :stringify_keys
    expect(object.keys).to eq [:abc]
    expect(copy.keys).to eq %w[abc]
  end

  it 'does not alter nested hashes and arrays of the original' do
    object.merge!(a: [{ b: 1 }], c: { d: 2 })
    copy = invoke_stringify :stringify_keys
    expect(copy).to eq('a' => [{ 'b' => 1 }], 'c' => { 'd' => 2 })
    expect(object).to eq(a: [{ b: 1 }], c: { d: 2 })
    object.values.flatten.each { |hash| expect(hash).not_to be_a(Hashie::Extensions::StringifyKeys) }
  end
end

describe Hashie::Extensions::StringifyKeys do
  include_context 'included hash module'
  let(:object) { subject }

  describe '#stringify_keys!' do
    it_behaves_like 'stringify_keys!'

    it 'returns itself' do
      expect(subject.stringify_keys!).to eq subject
    end
  end

  describe '#stringify_keys' do
    it_behaves_like 'stringify_keys'
  end

  context 'class methods' do
    subject { described_class }

    let(:object) { {} }

    describe '.stringify_keys' do
      it_behaves_like 'stringify_keys'
    end

    describe '.stringify_keys!' do
      it_behaves_like 'stringify_keys!'

      it 'extends a plain Hash with the module' do
        expect(subject.stringify_keys!({})).to be_a(described_class)
      end

      it 'does not extend a Hash whose class already defines stringify_keys!' do
        klass = Class.new(Hash) { def stringify_keys!; end }
        hash = subject.stringify_keys!(klass[:a, 1])
        expect(hash).not_to be_a(described_class)
        expect(hash).to eq('a' => 1)
      end
    end
  end

  context 'singleton methods' do
    subject { Hash }

    let(:object) { subject.new.merge(a: 1, b: { c: 2 }).extend(described_class) }
    let(:expected_hash) { { 'a' => 1, 'b' => { 'c' => 2 } } }

    describe '.stringify_keys' do
      it 'does not raise error' do
        expect { object.stringify_keys }.not_to raise_error
      end

      it 'produces expected stringified hash' do
        expect(object.stringify_keys).to eq(expected_hash)
      end
    end

    describe '.stringify_keys!' do
      it 'does not raise error' do
        expect { object.stringify_keys! }.not_to raise_error
      end

      it 'produces expected stringified hash' do
        expect(object.stringify_keys!).to eq(expected_hash)
      end
    end
  end
end

describe Hashie do
  subject { described_class }

  let(:dummy_class) { Class.new(Hash) { include Hashie::Extensions::StringifyKeys } }
  let(:object) { {} }

  describe '.stringify_keys' do
    it_behaves_like 'stringify_keys'
  end

  describe '.stringify_keys!' do
    it_behaves_like 'stringify_keys!'
  end
end
