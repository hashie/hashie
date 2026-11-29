# frozen_string_literal: true

require_relative 'benchmark_helper'

UPDATE = { 'stargazers_count' => 81, 'topics' => %w[ruby api hashie], 'owner' => { 'site_admin' => true } }.freeze

duel 'Mash.new: a nested JSON response' do
  once { @repository = repository }
  Hashie::Mash.new(@repository)
end

duel 'Mash.new: 50 nested JSON responses' do
  once { @repositories = repositories }
  Hashie::Mash.new(@repositories)
end

duel 'Mash: read keys as methods' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash.name
  @mash.owner.login
  @mash.licenses.last.spdx_id
end

duel 'Mash: read keys with suffixes' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash.private?
  @mash.owner!.login
  @mash.homepage_
end

duel 'Mash: read keys with [] and dig' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash['name']
  @mash[:full_name]
  @mash.dig(:owner, :login)
end

duel 'Mash: read a missing key as a method' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash.missing
end

duel 'Mash: write new keys as methods' do |n|
  mashes = untimed { Array.new(n) { Hashie::Mash.new } }
  mashes.each { |mash| mash.name = 'Hello-World' }
end

duel 'Mash: overwrite a key as a method' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash.description = 'A first repository'
end

duel 'Mash: write a nested Hash as a method' do
  once do
    @mash = Hashie::Mash.new(repository)
    @owner = repository.fetch('owner').freeze
  end
  @mash.owner = @owner
end

duel 'Mash: respond_to? a key, a suffix and a missing name' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash.respond_to?(:name)
  @mash.respond_to?(:archived?)
  @mash.respond_to?(:missing)
end

duel 'Mash#deep_merge: a nested update' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash.deep_merge(UPDATE)
end

duel 'Mash#dup: a nested Mash' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash.dup
end

duel 'Mash#to_hash: a nested Mash' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash.to_hash
end

duel 'Mash#to_hash: 50 nested Mashes' do
  once { @mash = Hashie::Mash.new(repositories) }
  @mash.to_hash
end

duel 'Mash#to_hash: a nested Mash with Symbol keys' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash.to_hash(symbolize_keys: true)
end

duel 'Mash#to_json: a nested Mash' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash.to_json
end

duel 'Mash: fetch, key? and values_at' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash.fetch(:name)
  @mash.key?(:archived)
  @mash.values_at(:id, :full_name, :homepage)
end

duel 'Mash: slice, except and select' do
  once { @mash = Hashie::Mash.new(repository) }
  @mash.slice(:id, :name, :owner)
  @mash.except(:owner, :licenses)
  @mash.select { |key, _| key.start_with?('s') }
end
