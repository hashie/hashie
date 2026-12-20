# frozen_string_literal: true

require 'spec_helper'
require 'set'
require 'stringio'

describe Hashie::Extensions::DeepLocate do
  let(:hash) do
    {
      from: 0,
      size: 25,
      query: {
        bool: {
          must: [
            {
              query_string: {
                query: 'foobar',
                default_operator: 'AND',
                fields: [
                  'title^2',
                  '_all'
                ]
              }
            },
            {
              match: {
                field_1: 'value_1'
              }
            },
            {
              range: {
                lsr09: {
                  gte: 2014
                }
              }
            }
          ],
          should: [
            {
              match: {
                field_2: 'value_2'
              }
            }
          ],
          must_not: [
            {
              range: {
                lsr10: {
                  gte: 2014
                }
              }
            }
          ]
        }
      }
    }
  end

  describe '.deep_locate' do
    let(:key_and_value) { ->(key, value, _object) { key == :title && value == 'b' } }

    context 'if called with a non-callable comparator' do
      it 'creates a key comparator on-th-fly' do
        expect(described_class.deep_locate(:lsr10, hash))
          .to eq([hash[:query][:bool][:must_not][0][:range]])
      end
    end

    it 'locates enumerables for which the given comparator returns true for at least one element' do
      examples = [
        [
          ->(key, _value, _object) { key == :fields },
          [
            hash[:query][:bool][:must].first[:query_string]
          ]
        ],
        [
          ->(_key, value, _object) { value.is_a?(String) && value.include?('value') },
          [
            hash[:query][:bool][:must][1][:match],
            hash[:query][:bool][:should][0][:match]
          ]
        ],
        [
          lambda do |_key, _value, object|
            object.is_a?(Array) &&
              !object.extend(described_class).deep_locate(:match).empty?
          end,
          [
            hash[:query][:bool][:must],
            hash[:query][:bool][:should]
          ]
        ]
      ]

      examples.each do |comparator, expected_result|
        expect(described_class.deep_locate(comparator, hash)).to eq(expected_result)
      end
    end

    it 'returns an empty array if nothing was found' do
      expect(described_class.deep_locate(:muff, foo: 'bar')).to eq([])
    end

    context 'with a Hash' do
      it 'passes each key, value and the hash to the comparator' do
        object = { title: 'a', pages: 1 }
        calls = []

        described_class.deep_locate(->(*args) { (calls << args) && false }, object)

        expect(calls).to eq [[:title, 'a', object], [:pages, 1, object]]
      end

      it 'searches nested values without copying them' do
        object = { book: { title: 'b' } }

        expect(object).not_to receive(:values)
        expect(described_class.deep_locate(key_and_value, object)).to eq [{ title: 'b' }]
      end
    end

    context 'with an Array' do
      it 'passes a nil key, each element and the array to the comparator' do
        object = %w[a b]
        calls = []

        described_class.deep_locate(->(*args) { (calls << args) && false }, object)

        expect(calls).to eq [[nil, 'a', object], [nil, 'b', object]]
      end

      it 'searches nested elements without copying them' do
        object = [{ title: 'b' }]

        expect(object).not_to receive(:entries)
        expect(described_class.deep_locate(key_and_value, object)).to eq [{ title: 'b' }]
      end
    end

    context 'with other enumerables' do
      it 'searches the members of a Struct' do
        pair = Struct.new(:left, :right)
        object = pair.new({ title: 'a' }, [{ title: 'b' }])

        expect(described_class.deep_locate(:title, object)).to eq [{ title: 'a' }, { title: 'b' }]
      end

      it 'searches the elements of a Set' do
        object = Set[{ title: 'a' }, [{ title: 'b' }]]

        expect(described_class.deep_locate(:title, object)).to eq [{ title: 'a' }, { title: 'b' }]
      end

      it 'searches the elements of an Enumerator' do
        object = [{ title: 'a' }, { book: { title: 'b' } }].each

        expect(described_class.deep_locate(:title, object)).to eq [{ title: 'a' }, { title: 'b' }]
      end
    end

    context 'with a stream' do
      let(:stream) { ->(_key, value, _object) { value.respond_to?(:read) } }

      it 'does not read a File' do
        File.open(__FILE__, 'rb') do |file|
          file.seek(3)
          object = { file: file }

          expect(described_class.deep_locate(stream, object)).to eq [object]
          expect(file.pos).to eq 3
        end
      end

      it 'does not read a stream in memory' do
        io = StringIO.new("title\nb\n")
        object = [{ io: io }]

        expect(described_class.deep_locate(stream, object)).to eq [{ io: io }]
        expect(io.pos).to eq 0
      end

      it 'does not pass the lines of a stream to the comparator' do
        io = StringIO.new("a\nb\n")
        calls = []

        described_class.deep_locate(->(*args) { (calls << args) && false }, [io])

        expect(calls).to eq [[nil, io, [io]]]
      end

      it 'does not search a stream given as the object' do
        io = StringIO.new("a\nb\n")

        expect(described_class.deep_locate(->(_key, _value, _object) { true }, io)).to eq []
        expect(io.pos).to eq 0
      end

      it 'searches a Struct that has one method of a stream' do
        token = Struct.new(:pos, :children)
        object = token.new(1, [{ title: 'b' }])

        expect(described_class.deep_locate(:title, object)).to eq [{ title: 'b' }]
      end

      it 'does not search a Struct that has the two methods of a stream' do
        token = Struct.new(:pos, :rewind, :children)
        object = token.new(1, true, [{ title: 'b' }])

        expect(described_class.deep_locate(:title, object)).to eq []
      end
    end

    it 'does not search values that are not enumerable' do
      value = Object.new
      object = { title: 'b', other: value, list: [value] }

      expect(value).not_to receive(:any?)
      expect(described_class.deep_locate(key_and_value, object)).to eq [object]
    end

    it 'raises an ArgumentError for a hash that contains itself' do
      object = { title: 'a' }
      object[:self] = object
      expect { described_class.deep_locate(key_and_value, object) }
        .to raise_error(ArgumentError, 'stack level too deep searching nested data, which may contain itself')
    end

    it 'raises an ArgumentError for an array that contains itself' do
      list = [{ title: 'a' }]
      list << list
      expect { described_class.deep_locate(key_and_value, list) }
        .to raise_error(ArgumentError, 'stack level too deep searching nested data, which may contain itself')
    end

    it 'finds a hash referenced more than once without a cycle' do
      shared = { title: 'b' }
      expect(described_class.deep_locate(key_and_value, { first: shared, list: [shared] })).to eq [shared, shared]
    end
  end

  context 'if extending an existing object' do
    let(:extended_hash) do
      hash.extend(described_class)
    end

    it 'adds #deep_locate' do
      expect(extended_hash.deep_locate(:bool)).to eq([hash[:query]])
    end
  end

  context 'if included in a hash' do
    let(:derived_hash_with_extension_included) do
      Class.new(Hash) do
        include Hashie::Extensions::DeepLocate
      end
    end

    let(:instance) do
      derived_hash_with_extension_included.new.update(hash)
    end

    it 'adds #deep_locate' do
      expect(instance.deep_locate(:bool)).to eq([hash[:query]])
    end
  end
end
