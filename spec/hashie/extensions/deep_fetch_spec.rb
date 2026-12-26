# frozen_string_literal: true

require 'spec_helper'

module Hashie
  module Extensions
    describe DeepFetch do
      subject { Class.new(Hash) { include Hashie::Extensions::DeepFetch } }
      let(:hash) do
        {
          library: {
            books: [
              { title: 'Call of the Wild' },
              { title: 'Moby Dick' }
            ],
            shelves: nil,
            location: {
              address: '123 Library St.'
            }
          }
        }
      end
      let(:instance) { subject.new.update(hash) }

      describe '#deep_fetch' do
        it 'extracts a value from a nested hash' do
          expect(instance.deep_fetch(:library, :location, :address)).to eq('123 Library St.')
        end

        it 'extracts a value from a nested array' do
          expect(instance.deep_fetch(:library, :books, 1, :title)).to eq('Moby Dick')
        end

        it 'accepts a string index into a nested array' do
          expect(instance.deep_fetch(:library, :books, '1', :title)).to eq('Moby Dick')
        end

        it 'reads a string index with a leading zero as decimal' do
          users = subject.new.update(users: (0..10).to_a)
          expect(users.deep_fetch(:users, '010')).to eq(10)
          expect(users.deep_fetch(:users, '08')).to eq(8)
        end

        it 'returns the block value for a symbol key into a nested array' do
          value = instance.deep_fetch(:library, :books, :title) { 'block value' }
          expect(value).to eq('block value')
        end

        it 'raises an UndefinedPathError for a non-numeric key into a nested array' do
          expect do
            instance.deep_fetch(:library, :books, 'first')
          end.to(
            raise_error(
              DeepFetch::UndefinedPathError,
              'could not fetch path (`library > books > first`) at `first`'
            )
          )
        end

        context 'when one of the keys is not present' do
          context 'when a block is provided' do
            it 'returns the value of the block' do
              value = instance.deep_fetch(:library, :unknown_key, :location) { 'block value' }
              expect(value).to eq('block value')
            end
          end

          context 'when a block is not provided' do
            context 'when the nested object is an array' do
              it 'raises an UndefinedPathError' do
                expect do
                  instance.deep_fetch(:library, :books, 2)
                end.to(
                  raise_error(
                    DeepFetch::UndefinedPathError,
                    'could not fetch path (`library > books > 2`) at `2`'
                  )
                )
              end
            end

            context 'when the nested object is a hash' do
              it 'raises a UndefinedPathError' do
                expect do
                  instance.deep_fetch(:library, :location, :unknown_key)
                end.to(
                  raise_error(
                    DeepFetch::UndefinedPathError,
                    'could not fetch path (`library > location > unknown_key`) at `unknown_key`'
                  )
                )
              end
            end

            context 'when the nested object is missing' do
              it 'raises an UndefinedPathError' do
                expect do
                  instance.deep_fetch(:library, :unknown_key, :books)
                end.to(
                  raise_error(
                    DeepFetch::UndefinedPathError,
                    'could not fetch path (`library > unknown_key > books`) at `unknown_key`'
                  )
                )
              end
            end

            context 'when the nested object is nil' do
              it 'raises an UndefinedPathError' do
                expect do
                  instance.deep_fetch(:library, :shelves, :address)
                end.to(
                  raise_error(
                    DeepFetch::UndefinedPathError,
                    'could not fetch path (`library > shelves > address`) at `address`'
                  )
                )
              end
            end
          end
        end
      end
    end
  end
end
