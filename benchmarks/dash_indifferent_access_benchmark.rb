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

duel 'Dash.new: String keys with IndifferentAccess' do
  once { @attributes = repository.slice('id', 'name', 'full_name', 'description').freeze }
  IndifferentRepositoryDash.new(@attributes)
end
