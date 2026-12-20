# frozen_string_literal: true

require 'spec_helper'

describe Hashie::Extensions::Mash::SafeAssignment do
  class MashWithSafeAssignment < Hashie::Mash
    include Hashie::Extensions::Mash::SafeAssignment

    private

    def my_own_private
      :hello!
    end
  end

  context 'when included in Mash' do
    subject { MashWithSafeAssignment.new }

    context 'when not attempting to override a method' do
      it 'assigns just fine' do
        expect do
          subject.blabla = 'Test'
          subject.blabla = 'Test'
        end.not_to raise_error
      end
    end

    context 'when attempting to override a method' do
      it 'raises an error' do
        expect { subject.zip = 'Test' }.to raise_error(ArgumentError)
      end
    end

    context 'when attempting to override a private method' do
      it 'raises an error' do
        expect { subject.my_own_private = 'Test' }.to raise_error(ArgumentError)
      end

      it 'calls through to the original private method' do
        expect(subject.send(:my_own_private)).to eq(:hello!)
      end
    end

    context 'when attempting to initialize with predefined method' do
      it 'raises an error' do
        expect { MashWithSafeAssignment.new(zip: true) }.to raise_error(ArgumentError)
      end
    end

    context 'when setting as a hash key' do
      it 'still raises if conflicts with a method' do
        expect { subject[:zip] = 'Test' }.to raise_error(ArgumentError)
      end
    end
  end

  context 'when combined with TransformKeys' do
    subject { klass.new }

    let(:klass) do
      Class.new(Hashie::Mash) do
        include Hashie::Extensions::Mash::SafeAssignment
        include Hashie::Extensions::Mash::TransformKeys

        transform_keys_with(&:downcase)
      end
    end

    it 'raises an error when the transformed key conflicts with a method' do
      expect { subject[:ZIP] = 'Test' }.to raise_error(ArgumentError, 'the property `zip` clashes with an existing method')
      expect(subject).to be_empty
    end

    it 'raises an error when a method writer transforms to a conflicting key' do
      expect { subject.ZIP = 'Test' }.to raise_error(ArgumentError, /`zip` clashes/)
    end

    it 'assigns a transformed key that does not conflict' do
      subject[:NAME] = 'Ada'
      expect(subject.to_hash).to eq('name' => 'Ada')
    end
  end
end
