# frozen_string_literal: true

# A shared context that allows you to check the output of Hashie's logger.
#
# It replaces the logger of the whole process. Tag the group `:exclusive`, so that fast_rspec does
# not run it beside others on JRuby, where specs run in threads.
#
# @example
#   describe 'logging', :exclusive do
#     include_context 'with a logger'
#
#     it 'logs info message' do
#       Hashie.logger.info 'What is happening in here?!'
#
#       expect(logger_output).to match('What is happening in here?!')
#     end
#   end
RSpec.shared_context 'with a logger' do
  # @private
  let(:log) { StringIO.new }

  # The output string from the logger
  let(:logger_output) { log.rewind && log.string }

  around do |example|
    original_logger = Hashie.logger
    Hashie.logger = Logger.new(log)
    example.run
    Hashie.logger = original_logger
  end
end
