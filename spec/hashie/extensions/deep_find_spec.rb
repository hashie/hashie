# frozen_string_literal: true

require 'spec_helper'

describe Hashie::Extensions::DeepFind do
  subject { Class.new(Hash) { include Hashie::Extensions::DeepFind } }

  let(:hash) do
    {
      library: {
        books: [
          { title: 'Call of the Wild' },
          { title: 'Moby Dick' }
        ],
        shelves: nil,
        location: {
          address: '123 Library St.',
          title: 'Main Library'
        }
      }
    }
  end
  let(:instance) { subject.new.update(hash) }

  describe '#deep_find' do
    it 'detects a value from a nested hash' do
      expect(instance.deep_find(:address)).to eq('123 Library St.')
    end

    it 'detects a value from a nested array' do
      expect(instance.deep_find(:title)).to eq('Call of the Wild')
    end

    it 'returns nil if it does not find a match' do
      expect(instance.deep_find(:wahoo)).to be_nil
    end

    it 'raises an ArgumentError for a hash that contains itself' do
      instance[:self] = instance
      expect { instance.deep_find(:wahoo) }.to raise_error(ArgumentError, /may contain itself/)
    end
  end

  describe '#deep_find_all' do
    it 'detects all values from a nested hash' do
      expect(instance.deep_find_all(:title))
        .to eq(['Call of the Wild', 'Moby Dick', 'Main Library'])
    end

    it 'returns an empty array if it does not find any matches' do
      expect(instance.deep_find_all(:wahoo)).to eq([])
    end

    it 'returns an empty array from deep_select if it does not find any matches' do
      expect(instance.deep_select(:wahoo)).to eq([])
    end

    it 'returns an empty array when searching an empty hash' do
      expect(subject.new.deep_find_all(:title)).to eq([])
    end

    it 'preserves nil matches' do
      expect(instance.deep_find_all(:shelves)).to eq([nil])
    end

    context 'when match value is hash itself' do
      let(:hash) do
        {
          title: {
            type: :string
          },
          library: {
            books: [
              { title: 'Call of the Wild' },
              { title: 'Moby Dick' }
            ],
            shelves: nil,
            location: {
              address: '123 Library St.',
              title: 'Main Library'
            }
          }
        }
      end

      it 'detects all values from a nested hash' do
        expect(instance.deep_find_all(:title))
          .to eq([{ type: :string }, 'Call of the Wild', 'Moby Dick', 'Main Library'])
      end
    end
  end

  context 'on a Hash including Hashie::Extensions::IndifferentAccess' do
    subject(:instance) { klass[hash.dup].extend(described_class) }

    let(:klass) { Class.new(Hash) { include Hashie::Extensions::IndifferentAccess } }

    describe '#deep_find' do
      it 'indifferently detects a value from a nested hash' do
        expect(instance.deep_find(:address)).to eq('123 Library St.')
        expect(instance.deep_find('address')).to eq('123 Library St.')
      end

      it 'indifferently detects a value from a nested array' do
        expect(instance.deep_find(:title)).to eq('Call of the Wild')
        expect(instance.deep_find('title')).to eq('Call of the Wild')
      end

      it 'indifferently returns nil if it does not find a match' do
        expect(instance.deep_find(:wahoo)).to be_nil
        expect(instance.deep_find('wahoo')).to be_nil
      end
    end

    describe '#deep_find_all' do
      it 'indifferently detects all values from a nested hash' do
        expect(instance.deep_find_all(:title))
          .to eq(['Call of the Wild', 'Moby Dick', 'Main Library'])
        expect(instance.deep_find_all('title'))
          .to eq(['Call of the Wild', 'Moby Dick', 'Main Library'])
      end

      it 'indifferently returns an empty array if it does not find any matches' do
        expect(instance.deep_find_all(:wahoo)).to eq([])
        expect(instance.deep_find_all('wahoo')).to eq([])
      end
    end
  end
end
