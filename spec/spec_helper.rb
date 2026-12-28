# frozen_string_literal: true

# First, ahead of the RSpec that other gems bring into the bundle. The Gemfile has it from Ruby 3.2.
require 'fast_rspec' if Gem::Version.new(RUBY_VERSION) >= Gem::Version.new('3.2')

if ENV['CI']
  require 'simplecov'
  require 'simplecov-lcov'

  SimpleCov::Formatter::LcovFormatter.config.report_with_single_file = true
  SimpleCov::Formatter::LcovFormatter.config.single_report_path = 'coverage/lcov.info'
  SimpleCov.formatter = SimpleCov::Formatter::MultiFormatter.new([
                                                                   SimpleCov::Formatter::HTMLFormatter,
                                                                   SimpleCov::Formatter::LcovFormatter
                                                                 ])
  SimpleCov.start do
    add_filter '/spec/'
    add_filter '/script/'
  end
end

require 'pry'

require 'rspec'
require 'hashie'
require 'json'
require 'psych'
require 'rspec/pending_for'
require './spec/support/logger'
require './spec/support/matchers'

Dir[File.expand_path(File.join(__dir__, 'support', '**', '*'))].each { |file| require file }

RSpec.configure do |config|
  config.expect_with :rspec do |expect|
    expect.syntax = :expect
  end
  config.warnings = true
end
