# frozen_string_literal: true

require_relative 'benchmark_helper'

class KeepingMash < Hashie::Mash
  include Hashie::Extensions::Mash::KeepOriginalKeys
end

class PermissiveMash < Hashie::Mash
  include Hashie::Extensions::Mash::PermissiveRespondTo
end

class IndifferentHash < Hash
  include Hashie::Extensions::MergeInitializer
  include Hashie::Extensions::IndifferentAccess
end

class MethodHash < Hash
  include Hashie::Extensions::MergeInitializer
  include Hashie::Extensions::MethodAccess
end

class OverridingHash < Hash
  include Hashie::Extensions::MethodAccessWithOverride
end

class DeepHash < Hash
  include Hashie::Extensions::MergeInitializer
  include Hashie::Extensions::DeepFetch
  include Hashie::Extensions::DeepFind
end

KEYS = %i[id name full_name description homepage].freeze

duel 'Mash: read keys given as Symbols as methods' do
  once { @mash = Hashie::Mash.new(repository_attributes(*KEYS)) }
  @mash.id
  @mash.name
  @mash.full_name
  @mash.description
  @mash.homepage
end

duel 'KeepOriginalKeys: read Symbol keys as methods' do
  once { @mash = KeepingMash.new(repository_attributes(*KEYS)) }
  @mash.id
  @mash.name
  @mash.full_name
  @mash.description
  @mash.homepage
end

duel 'KeepOriginalKeys: read String keys as methods' do
  once { @mash = KeepingMash.new(repository.slice(*KEYS.map(&:to_s))) }
  @mash.id
  @mash.name
  @mash.full_name
  @mash.description
  @mash.homepage
end

duel 'PermissiveRespondTo: include in a Mash subclass' do |n|
  classes = untimed { Array.new(n) { Class.new(Hashie::Mash) } }
  classes.each { |klass| klass.include(Hashie::Extensions::Mash::PermissiveRespondTo) }
end

duel 'Mash.new: a flat Hash' do
  Hashie::Mash.new(a: 1)
end

duel 'PermissiveRespondTo: Mash.new' do
  PermissiveMash.new(a: 1)
end

duel 'PermissiveRespondTo: write a new key as a method' do |n|
  mashes = untimed { Array.new(n) { PermissiveMash.new } }
  mashes.each { |mash| mash.a = 1 }
end

duel 'PermissiveRespondTo: overwrite a key as a method' do
  once { @mash = PermissiveMash.new(a: 1) }
  @mash.a = 1
end

duel 'IndifferentAccess: new from a nested JSON response' do |n|
  attributes = untimed { Array.new(n) { repository } }
  attributes.each { |hash| IndifferentHash.new(hash) }
end

duel 'IndifferentAccess: read String and Symbol keys' do
  once { @hash = IndifferentHash.new(repository) }
  @hash['name']
  @hash[:full_name]
  @hash[:owner]['login']
  @hash.fetch(:homepage)
  @hash.key?(:archived)
end

duel 'IndifferentAccess: write String and Symbol keys' do
  once { @hash = IndifferentHash.new(repository) }
  @hash[:description] = 'A first repository'
  @hash['homepage'] = 'https://example.com'
  @hash.store(:stargazers_count, 81)
end

# Both convert nested hashes in place, so every iteration gets its own.
duel 'SymbolizeKeys: a nested JSON response' do |n|
  hashes = untimed { Array.new(n) { repository } }
  hashes.each { |hash| Hashie::Extensions::SymbolizeKeys.symbolize_keys(hash) }
end

duel 'StringifyKeys: a nested JSON response' do |n|
  hashes = untimed { Array.new(n) { repository.transform_keys(&:to_sym) } }
  hashes.each { |hash| Hashie::Extensions::StringifyKeys.stringify_keys(hash) }
end

duel 'DeepFind and DeepFetch: nested keys' do
  once { @hash = DeepHash.new(repository) }
  @hash.deep_find('login')
  @hash.deep_find_all('spdx_id')
  @hash.deep_fetch('owner', 'login')
  @hash.deep_fetch('licenses', 1, 'spdx_id')
end

duel 'DeepFind: every match in 50 nested JSON responses' do
  once { @hash = DeepHash.new(repositories) }
  @hash.deep_find_all('login')
end

duel 'DeepFind: the first match in 50 nested JSON responses' do
  once { @hash = DeepHash.new(repositories) }
  @hash.deep_find('login')
end

# Rash reorders its patterns by how often they match, once every
# optimize_every reads. That's turned off, so every iteration does the
# same work.
RASH_PATTERNS = { /^hello/ => 'greeting', /world$/ => 'place', 1..10 => 'small', 'exact' => 'key' }.freeze

duel 'Rash: look up a String by Regexp' do
  once do
    @rash = Hashie::Rash.new(RASH_PATTERNS)
    @rash.optimize_every = Float::INFINITY
  end
  @rash['hello there']
end

duel 'Rash: look up a number by Range' do
  once do
    @rash = Hashie::Rash.new(RASH_PATTERNS)
    @rash.optimize_every = Float::INFINITY
  end
  @rash[5]
end

duel 'IndifferentAccess#merge!: one key into a nested JSON response' do
  once { @hash = IndifferentHash.new(repository) }
  @hash.merge!(stargazers_count: 81)
end

duel 'IndifferentAccess#merge: one key into a nested JSON response' do
  once { @hash = IndifferentHash.new(repository) }
  @hash.merge(stargazers_count: 81)
end

duel 'IndifferentAccess#merge!: resolve a conflict on a Symbol key with a block' do
  once { @hash = IndifferentHash.new(repository) }
  @hash.merge!(stargazers_count: 81) { |_key, _old, new| new }
end

duel 'IndifferentAccess#merge!: resolve a conflict with an indifferent hash with a block' do
  once do
    @hash = IndifferentHash.new(repository)
    @other = IndifferentHash.new(stargazers_count: 81)
  end
  @hash.merge!(@other) { |_key, _old, new| new }
end

duel 'MethodAccessWithOverride.new: a flat Hash' do
  once { @attributes = repository.slice('id', 'name', 'full_name', 'description', 'size').freeze }
  OverridingHash.new(@attributes)
end

duel 'MethodAccessWithOverride: write keys as methods' do
  once { @hash = OverridingHash.new(repository.slice('id', 'name', 'size')) }
  @hash.name = 'Hello-World'
  @hash.size = 108
end

duel 'MethodAccess: read, write and query keys as methods' do
  once { @hash = MethodHash.new(repository.slice('id', 'name', 'full_name')) }
  @hash.name
  @hash.full_name
  @hash.name = 'Hello-World'
  @hash.id?
end
