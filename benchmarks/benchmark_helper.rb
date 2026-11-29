# frozen_string_literal: true

require 'hashie'
require 'json'
require 'logger'

REPOSITORY_JSON = File.read(File.join(__dir__, 'fixtures', 'repository.json')).freeze

def repository
  JSON.parse(REPOSITORY_JSON)
end

# A large response: what one page of an API's results might hold.
def repositories
  { 'items' => Array.new(50) { repository } }
end

def repository_attributes(*names)
  repository.slice(*names.map(&:to_s)).transform_keys(&:to_sym).freeze
end

# Keep collision checks without timing log output.
Hashie.logger = Logger.new(nil)
