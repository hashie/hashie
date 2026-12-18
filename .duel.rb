# frozen_string_literal: true

Duel.configure do |c|
  c.benchmarks = 'benchmarks/**/*_benchmark.rb'
  c.watch += ['Gemfile']
  c.comment = :results
  # Two at once on GitHub's 4-CPU runners failed identical code.
  c.jobs = 1
  # Identical-code comparisons exceeded Duel's default CPU margin.
  # Comparing with ZRuby (see below), report each ratio instead of measuring a slower one again and failing.
  c.measure('cpu', limit: ENV.key?('DUEL_ZRUBY') ? 100 : 1.05)
  # With 12 workers, the fastest benchmarks' timings were often too close to call.
  c.processes = 24
  c.warm = 2

  # Compare CRuby with ZRuby (https://github.com/tenderlove/zruby) on the same code: the candidate,
  # a copy of this tree in DUEL_CANDIDATE, runs on the zruby binary in DUEL_ZRUBY through script/zruby.
  if ENV.key?('DUEL_ZRUBY')
    candidate = File.expand_path(ENV.fetch('DUEL_CANDIDATE'))
    zruby = File.expand_path('script/zruby', __dir__)
    c.ruby = ->(root) { File.expand_path(root) == candidate ? zruby : RbConfig.ruby }
  end
end
