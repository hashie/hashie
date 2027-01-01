Contributing to Hashie
======================

Hashie is work of [many contributors](https://github.com/hashie/hashie/graphs/contributors). You're encouraged to submit [pull requests](https://github.com/hashie/hashie/pulls), [propose features and discuss issues](https://github.com/hashie/hashie/issues).

#### Fork the Project

Fork the [project on Github](https://github.com/hashie/hashie) and check out your copy.

```
git clone https://github.com/contributor/hashie.git
cd hashie
git remote add upstream https://github.com/hashie/hashie.git
```

#### Create a Topic Branch

Make sure your fork is up-to-date and create a topic branch for your feature or bug fix.

```
git checkout master
git pull upstream master
git checkout -b my-feature-branch
```

#### Install dependencies

You can use the setup script to install dependencies for the gem and its integration tests.

```
bin/setup
```

#### Test

Ensure that you can build the project and run tests.

```
bundle exec rake
```

CI reports code coverage to Coveralls. Coverage excludes `spec/` and `script/`; their tests and executable examples still run.

#### Benchmark

The benchmarks in [benchmarks](benchmarks) guard each pull request that changes `lib`: the Perf workflow runs them with [Duel](https://github.com/sferik/duel-ruby), once each with the interpreter, YJIT and ZJIT, on the pull request and on the branch it targets, side by side, and fails a pull request that makes them slower or allocate more. A scenario on a hot path, which a change to Hashie could slow down, goes there, in a `benchmarks/*_benchmark.rb` file; an extension gets its own scenarios next to the plain `Mash` ones. To run them, on Ruby 3.4 or later:

```
BUNDLE_GEMFILE=gemfiles/duel.gemfile bundle install
BUNDLE_GEMFILE=gemfiles/duel.gemfile bundle exec duel
```

`duel --base v6.0.0` compares the working tree with another ref, `--filter PermissiveRespondTo` selects scenarios, and `--json PATH` exports per-iteration results. Duel computes ratios between refs for the same scenario, not between extension and plain `Mash` scenarios; the old within-ref comparison tables and byte-memory report are not preserved.

The ZRuby workflow runs the same benchmarks on CRuby and on [ZRuby](https://github.com/tenderlove/zruby), a Ruby implementation in Zig, with `duel runtimes`. `.duel.rb` names four runtimes: `interpreter`, `yjit`, `zjit` and `zruby`. The report says how many times slower or faster each one is than the interpreter. It never fails on a ratio, and the check should not be required. Duel leaves out a benchmark file that ZRuby can't load and says why, so a benchmark of something ZRuby doesn't support yet goes in a file of its own, as in `benchmarks/dash_indifferent_access_benchmark.rb`. The job's summary has the report. To run the comparison on an Apple Silicon Mac, with the [ZRuby release](https://github.com/tenderlove/zruby/releases) that the workflow pins:

```
gh release download 'v2026-12-26-1449+c3964b6' --repo tenderlove/zruby --pattern zruby-aarch64-macos.tar.gz --dir tmp --clobber
(cd tmp && echo '7d165a2dd049eea7cba213ad99974ff4af15062783995139d11416025595a3fc  zruby-aarch64-macos.tar.gz' | shasum -a 256 -c && tar -xzf zruby-aarch64-macos.tar.gz)
BUNDLE_GEMFILE=gemfiles/duel.gemfile bundle exec duel runtimes
```

That starts the 24 workers that `.duel.rb` asks for on each runtime; the workflow passes `--processes 6`, which is quicker. On a Ruby built without YJIT or ZJIT, or older than 4.0, which has no ZJIT, Duel reports those two as errors and exits 1. Name the runtimes to compare instead, as in `duel runtimes interpreter zruby`. Set `ZRUBY` to the path of a `zruby` binary that is somewhere else.

To move to another ZRuby release, change the tag and the checksum here and in `.github/workflows/zruby.yml`. `shasum -a 256 zruby-aarch64-macos.tar.gz` gives the checksum of a downloaded archive.

#### Write Tests

Try to write a test that reproduces the problem you're trying to fix or describes a feature that you want to build. Add to [spec/hashie](spec/hashie).

We definitely appreciate pull requests that highlight or reproduce a problem, even without a fix.

#### Write Code

Implement your feature or bug fix.

Ruby style is enforced with [Rubocop](https://github.com/bbatsov/rubocop), run `bundle exec rake rubocop` on Ruby 3.2 or newer and fix any style issues highlighted. Exception messages should start with a lowercase letter and have no trailing punctuation, matching Ruby's built-in exceptions.

RuboCop scans Ruby sources, specs, benchmarks, gem manifests, and Ruby scripts across the project, with new cops enabled by default. Ruby files must use `# frozen_string_literal: true`. Existing offenses that cannot be safely corrected are tracked in `.rubocop_todo.yml`.

On MRI Ruby 3.2 or newer, RuboCop also checks spelling in Ruby comments and strings and documentation with `rubocop-spellcheck`. The plugin's native dependencies are not installed on JRuby. Fix typos in the source and add intentional project terms to `.spellcheck.txt`, one word per line. Run only the spelling check with `bundle exec rubocop --only Spellcheck/Spelling`. If regenerating vocabulary with `--auto-gen-config`, review the word list so genuine typos are not accepted and preserve the existing `.rubocop_todo.yml` baseline.

Name private and protected implementation helpers with one leading underscore. Keep Ruby callbacks and documented extension hooks under their required names. Double-underscore aliases such as `__size` in `MethodAccessWithOverride` are a public feature for accessing overridden methods, not an internal-helper convention. Generated accessors must not replace existing methods, including private and protected helpers.

Make sure that `bundle exec rake` completes without errors.

#### Write Documentation

Document any external behavior in the [README](README.md).

YARD examples cover every public class, module, and method declared in `lib`, and are executable:

```
bundle exec rake docs:examples
bundle exec rspec spec/documentation_examples_spec.rb
```

The dedicated documentation CI job runs both commands on Ruby 4.0. Railtie and ActiveSupport integration examples run separately on Ruby 3.3 with the real Rails 7 integration bundle: `BUNDLE_GEMFILE=spec/integration/rails_7/Gemfile bundle exec ruby -Ilib script/test_documentation_examples.rb --rails`. Both runs check coverage for all library files; only execution is partitioned by dependency requirements. Each `@example` must be self-contained: Hashie is loaded automatically, but local variables and class definitions are not shared between examples. Put expected Ruby values in inline, single-line `# =>` comments (or `#=>`); the runner evaluates the expression and compares it to the expected value with RSpec equality assertions. Multiline setup is supported, but standalone result comments and examples without assertions fail rather than passing unchecked. For example:

```ruby
# @example Convert keys without changing a flat hash
#   hash = { name: 'Ruby' }
#   Hashie.stringify_keys(hash) # => { 'name' => 'Ruby' }
#   hash # => { name: 'Ruby' }
```

The runner uses maintained YARD parsing and the existing RSpec dependency, rather than importing #421's old yard-doctest/yardstick/inch/Guard stack. Each public class, module, and method needs its own `@example`; a class-level example does not cover its methods. Private methods and APIs already marked `@private` or `@api private` (including their descendants) do not need examples. Do not mark public APIs private merely to avoid documenting them. All `@example` tags are executed, even on internal APIs.

The focused specs verify successful execution, incorrect expected values causing a nonzero exit, missing public API examples failing coverage, and internal APIs not requiring coverage. Empty selections also fail. To test selected files, run `bundle exec ruby -Ilib script/test_documentation_examples.rb path/to/file.rb`; the default selection discovers `lib/**/*.rb`, so new files are included automatically.

This follows [@michaelherold's documentation in #421](https://github.com/hashie/hashie/pull/421), including its key-conversion examples, and extends executable coverage across the public API. Publishing and versioned GitHub Pages remain separate work; published documentation remains on [RubyDoc.info](https://www.rubydoc.info/gems/hashie). The original PR remains a reference and should not be closed automatically.

Fenced Ruby examples in the README are parsed with Kramdown's GFM parser and executed in the documentation CI job. Install the isolated documentation bundle, which supplies real Rails, ActiveModel, and dry-types dependencies, then run:

```bash
BUNDLE_GEMFILE=spec/documentation/Gemfile bundle install
bundle exec rake docs:readme
```

The runner executes Ruby without rewriting output comments into assertions. Examples demonstrating exceptions rescue the expected exception explicitly. Each example runs in its own namespace and temporary directory; related snippets share a namespace when preceded by matching `<!-- hashie:example descriptive-name -->` comments. Hashie is loaded automatically; snippets require their other dependencies. Shell, YAML, and other non-Ruby fences are not executed. Only run trusted documentation: this is not a sandbox.

#### Update Changelog

Add a line to [CHANGELOG](CHANGELOG.md) under *Unreleased*. Make it look like every other line, including the pull request number, your name and link to your Github account.

```
* [#123](https://github.com/hashie/hashie/pull/123): Reticulated splines - [@contributor](https://github.com/contributor).
```

Include the pull request number in your first commit. Issues and pull requests share one sequence of numbers, so your pull request gets the next number after the newest issue or pull request. Find the newest number on the [issues page](https://github.com/hashie/hashie/issues?q=sort%3Acreated-desc), or with `gh`, and add one.

```
gh api 'repos/hashie/hashie/issues?state=all&per_page=1' --jq '.[0].number'
```

There are several categorizations of changes that you can choose from. Add your line to the appropriate section, following these conventions:

* **Added** - When you add a new behavior to any class or module (or add a new extension) that does not break backwards compatibility, you should mark it as "added". This is generally a fully new behavior that does not touch any pre-existing public API. Changes here require a MINOR version bump, following the Semantic Versioning specification.
* **Changed** - You should mark any change to the behavior of a public API on any class or module as "changed". Changes here require a MAJOR version bump, following the Semantic Versioning specification.
* **Deprecated** - Any time you deprecate part of the public API on any class or module you should mark the change as "deprecated". Deprecated behavior will be removed in the next MAJOR version bump, but should be left in until then. Changes here require a MINOR version bump, following the Semantic Versioning specification.
* **Removed** - You should mark any behavior that you removed from a public API on any class or module as "removed". Changes here require a MAJOR version bump, following the Semantic Versioning specification.
* **Fixed** - Any time you fix a bug you should mark as "fixed". Changes here require a PATCH version bump.
* **Security** - You should mark any security issue that you fix as "security". Changes here require a PATCH version bump.
* **Miscellaneous** - Mark any other changes you make (i.e. documentation updates, test harness changes, etc.) as "miscellaneous". Changes here require a PATCH version bump.

#### Commit Changes

Make sure git knows your name and email address:

```
git config --global user.name "Your Name"
git config --global user.email "contributor@example.com"
```

Writing good commit logs is important. A commit log should describe what changed and why.

```
git add ...
git commit
```

#### Push

```
git push origin my-feature-branch
```

#### Make a Pull Request

Go to https://github.com/contributor/hashie and select your feature branch. Click the 'Pull Request' button and fill out the form. Pull requests are usually reviewed within a few days.

#### Rebase

If you've been working on a change for a while, rebase with upstream/master.

```
git fetch upstream
git rebase upstream/master
git push origin my-feature-branch -f
```

#### Check the Pull Request Number

Someone else may open an issue or a pull request before you do, so check that the number in your [CHANGELOG](CHANGELOG.md) line matches your pull request. If it doesn't, correct both the label and the URL. Amend your previous commit and force push the changes, instead of adding a commit.

```
git commit --amend
git push origin my-feature-branch -f
```

#### Check on Your Pull Request

Go back to your pull request after a few minutes and see whether it passed muster with Travis-CI. Everything should look green, otherwise fix issues and amend your commit as described above.

#### Be Patient

It's likely that your change will not be merged and that the nitpicky maintainers will ask you to do more, or fix seemingly benign problems. Hang on there!

#### Thank You

Please do know that we really appreciate and value your time and work. We love you, really.
