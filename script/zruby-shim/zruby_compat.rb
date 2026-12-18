# frozen_string_literal: true

# Fills in what ZRuby is missing for Duel and the benchmarks, loaded first by script/zruby.

# Duel names `NoMemoryError`, which is an `Exception` in CRuby.
class NoMemoryError < Exception; end unless defined?(NoMemoryError) # rubocop:disable Lint/InheritException

# Duel calls `File.dirname(path, levels)`, and ZRuby takes only a path.
dirname_levels = begin
  File.dirname('/a/b', 2)
  true
rescue ArgumentError
  false
end

unless dirname_levels
  File.singleton_class.prepend(Module.new do
    def dirname(path, levels = 1)
      levels.times.reduce(path) { |dir, _| super(dir) }
    end
  end)
end

# Hashie's Dash::IndifferentAccess calls `Module#included_modules`, which ZRuby doesn't have.
unless Module.method_defined?(:included_modules)
  class Module
    def included_modules
      ancestors.grep_v(Class)
    end
  end
end

# Duel's worker reads `Gem`, and ZRuby doesn't load RubyGems by default.
require 'rubygems'
