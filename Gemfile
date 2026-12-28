# frozen_string_literal: true

source 'http://rubygems.org'

gemspec

group :development do
  gem 'bundler'
  gem 'commonmarker', '~> 2.10', require: false if RUBY_ENGINE == 'ruby' && Gem::Version.new(RUBY_VERSION) >= Gem::Version.new('3.3')
  gem 'guard', '~> 2.6.1'
  gem 'guard-rspec', '~> 4.3.1', require: false
  gem 'guard-yield', '~> 0.1.0', require: false
  gem 'mutex_m'
  gem 'pry'
  gem 'rubocop', '1.91.0'
  gem 'rubocop-exception_messages' if Gem::Version.new(RUBY_VERSION) >= Gem::Version.new('3.2')
  gem 'rubocop-rake'
  gem 'rubocop-rspec'
  gem 'rubocop-spellcheck', '~> 0.2', require: false if RUBY_ENGINE == 'ruby' && Gem::Version.new(RUBY_VERSION) >= Gem::Version.new('3.2')
  gem 'ruby-gem-release', '0.11.0', require: false if RUBY_ENGINE == 'ruby' && Gem::Version.new(RUBY_VERSION) >= Gem::Version.new('3.3')
  gem 'yard', '~> 0.9.45', require: false
end

group :test do
  # ActiveSupport required to test compatibility with ActiveSupport Core Extensions.
  gem 'activesupport', '~> 5.x', require: false
  gem 'danger-changelog', require: false
  gem 'danger-pr-comment', require: false
  gem 'danger-toc', require: false
  gem 'rake'
  # fast_rspec takes the place of RSpec and of the coverage gem. It needs Ruby 3.2.
  if Gem::Version.new(RUBY_VERSION) >= Gem::Version.new('3.2')
    gem 'fast_rspec', '~> 1.2'
  else
    gem 'rspec', '~> 3'
    gem 'simplecov'
  end
  gem 'rspec-pending_for', '~> 0.1'
  gem 'simplecov-lcov', require: false
end
