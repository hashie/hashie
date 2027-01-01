# frozen_string_literal: true

Duel.configure do |c|
  c.benchmarks = 'benchmarks/**/*_benchmark.rb'
  c.watch += ['Gemfile']
  # A Duel update should run the benchmarks too.
  c.watch += ['gemfiles/duel.gemfile']
  c.comment = :results
  # Two at once on GitHub's 4-CPU runners failed identical code.
  c.jobs = 1
  # Identical-code comparisons exceeded Duel's default CPU margin.
  c.measure('cpu', limit: 1.05)
  # With 12 workers, the fastest benchmarks' timings were often too close to call.
  c.processes = 24
  c.warm = 2

  # `duel runtimes` compares the benchmarks on these, each with the first.
  # Plain `duel` uses none of them.
  # ZRuby (https://github.com/tenderlove/zruby) runs outside the bundle, which isn't installed for it: Hashie needs no gems.
  c.runtime :interpreter, jit: :none
  c.runtime :yjit, jit: :yjit
  c.runtime :zjit, jit: :zjit
  zruby = ENV.fetch('ZRUBY', '')
  c.runtime :zruby, ruby: zruby.empty? ? 'tmp/zruby-aarch64-macos/bin/zruby' : zruby, bundle: false
end
