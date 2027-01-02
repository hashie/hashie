# frozen_string_literal: true

require 'spec_helper'

describe Hashie::Rash do
  subject do
    described_class.new(
      /hello/ => 'hello',
      /world/ => 'world',
      'other' => 'whee',
      true => false,
      1 => 'awesome',
      1..1000 => 'rangey',
      /(bcd)/ => proc { |m| m[1] }
      # /.+/ => "EVERYTHING"
    )
  end

  it 'finds strings' do
    expect(subject['other']).to eq 'whee'
    expect(subject['well hello there']).to eq 'hello'
    expect(subject['the world is round']).to eq 'world'
    expect(subject.all('hello world').sort).to eq %w[hello world]
  end

  it 'yields the exact match and stops when the key exists verbatim' do
    results = []
    subject.all('other') { |value| results << value }
    expect(results).to eq ['whee']
  end

  it 'finds regexps' do
    expect(subject[/other/]).to eq 'whee'
  end

  it 'finds other objects' do
    expect(subject[true]).to be false
    expect(subject[1]).to eq 'awesome'
  end

  it 'finds numbers from ranges' do
    expect(subject[250]).to eq 'rangey'
    expect(subject[999]).to eq 'rangey'
    expect(subject[1000]).to eq 'rangey'
    expect(subject[1001]).to be_nil
  end

  it 'finds floats from ranges' do
    expect(subject[10.1]).to eq 'rangey'
    expect(subject[1.0]).to eq 'rangey'
    expect(subject[1000.1]).to be_nil
  end

  it 'evaluates proc values' do
    expect(subject['abcdef']).to eq 'bcd'
    expect(subject['ffffff']).to be_nil
  end

  it 'finds using the find method' do
    expect(subject.fetch(10.1)).to eq 'rangey'
    expect(subject.fetch(true)).to be false
  end

  it 'raises in find unless a key matches' do
    expect { subject.fetch(1_000_000) }.to raise_error(KeyError)
  end

  it 'yields in find unless a key matches' do
    expect { |y| subject.fetch(1_000_000, &y) }.to yield_control
    expect { |y| subject.fetch(10.1, &y) }.not_to yield_control
  end

  it 'gives a default value' do
    expect(subject.fetch(10.1, 'noop')).to eq 'rangey'
    expect(subject.fetch(1_000_000, 'noop')).to eq 'noop'
    expect(subject.fetch(1_000_000, 'noop')).to eq 'noop'
    expect(subject.fetch(1_000_000) { |k| k }).to eq 1_000_000
    expect(subject.fetch(1_000_000, 'op')).to eq 'op'
  end

  it 'gives a default value of nil or false' do
    expect(subject.fetch(1_000_000, nil)).to be_nil
    expect(subject.fetch(1_000_000, false)).to be false
  end

  it 'responds to hash methods' do
    expect(subject.respond_to?(:to_a)).to be true
    expect(subject.methods).not_to include(:to_a)
  end

  it 'delegates missing methods to the underlying hash' do
    expect(subject.size).to eq subject.instance_variable_get(:@hash).size
  end

  it 'delegates predicate methods that return false instead of raising NoMethodError' do
    expect(subject.empty?).to be false
    expect(subject.key?('missing')).to be false
    expect(subject.include?('missing')).to be false
    expect(described_class.new.empty?).to be true
  end

  it 'delegates methods that return nil instead of raising NoMethodError' do
    expect(described_class.new.first).to be_nil
  end

  it 'raises NoMethodError for methods the underlying hash does not respond to' do
    expect { subject.unknown_operation }.to raise_error(NoMethodError)
  end

  it 'raises an ArgumentError when fetch is called with the wrong number of arguments' do
    expect { subject.fetch }.to raise_error(ArgumentError, 'expected 1-2 arguments, got `0`')
    expect do
      subject.fetch(1, 2, 3)
    end.to raise_error(ArgumentError, 'expected 1-2 arguments, got `3`')
  end

  it 'does not lose keys' do
    subject.optimize_every = 1
    expect(subject['hello']).to eq('hello')
    expect(subject['world']).to eq('world')
  end
end
