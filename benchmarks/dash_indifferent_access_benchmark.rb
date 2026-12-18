# frozen_string_literal: true

require_relative 'benchmark_helper'

# In a file of its own, because ZRuby can't load it yet: it has no Module#included_modules,
# which including Dash::IndifferentAccess calls. `duel runtimes` leaves out a whole file that doesn't load.
class IndifferentRepositoryDash < Hashie::Dash
  include Hashie::Extensions::Dash::IndifferentAccess

  property :id
  property :name
  property :full_name
  property :description
end

class IndifferentRepositoryTrash < Hashie::Trash
  include Hashie::Extensions::Dash::IndifferentAccess

  property :id
  property :title, from: :full_name
  property :stars, from: :stargazers_count
  property :topics, transform_with: ->(topics) { topics.join(', ') }
end

duel 'Dash.new: String keys with IndifferentAccess' do
  once { @attributes = repository.slice('id', 'name', 'full_name', 'description').freeze }
  IndifferentRepositoryDash.new(@attributes)
end

duel 'Dash: read and write properties with IndifferentAccess' do
  once { @dash = IndifferentRepositoryDash.new(repository.slice('id', 'name', 'full_name', 'description')) }
  @dash.name
  @dash[:full_name]
  @dash['description']
  @dash.description = 'A first repository'
  @dash['name'] = 'Hello-World'
end

duel 'Trash.new: String keys with IndifferentAccess' do
  once { @attributes = repository.slice('id', 'full_name', 'stargazers_count', 'topics').freeze }
  IndifferentRepositoryTrash.new(@attributes)
end

duel 'Dash#to_h: with IndifferentAccess' do
  once { @dash = IndifferentRepositoryDash.new(repository.slice('id', 'name', 'full_name')) }
  @dash.to_h
end
