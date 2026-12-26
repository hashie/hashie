# frozen_string_literal: true

require 'spec_helper'

describe Array do
  describe '#inspect' do
    it 'pretty prints as a Hashie::Array' do
      array = Hashie::Array.new(%i[a b c])
      expect(array.inspect).to eq('#<Hashie::Array [:a, :b, :c]>')
    end
  end

  describe '#dig' do
    let(:array) { Hashie::Array.new(%i[a b c]) }

    it 'works with a string index' do
      expect(array.dig('0')).to eq(:a)
    end

    it 'reads a string index with a leading zero as decimal' do
      expect(Hashie::Array.new((0..10).to_a).dig('010')).to eq(10)
      expect(Hashie::Array.new((0..9).to_a).dig('08')).to eq(8)
    end

    it 'works with a numeric index' do
      expect(array.dig(1)).to eq(:b)
    end

    it 'passes symbol keys to nested hashes' do
      expect(Hashie::Array[{ name: 'Ada' }].dig('0', :name)).to eq('Ada')
    end

    it 'passes nil keys to nested hashes' do
      expect(Hashie::Array[{ nil => 'default' }].dig(0, nil)).to eq('default')
    end

    context 'when array is empty' do
      let(:array) { Hashie::Array.new([]) }

      it 'works with a first numeric and next string index' do
        expect(array.dig(0, 'hello')).to be_nil
      end

      it 'throws an error with first string and next numeric index' do
        expect { array.dig('hello', 0) }.to raise_error(TypeError)
      end
    end
  end
end
