# frozen_string_literal: true

require 'rails_helper'
require 'rake'

RSpec.describe PdfOpening do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.new(id: 7, email: 'reader@example.edu') }

  it 'records the account ID, the document, how it was opened and when' do
    freeze_time do
      described_class.record(user: user, document_id: '123', view: 'linked')
      expect(described_class.last).to have_attributes(user_id: 7, document_id: '123', view: 'linked', created_at: Time.current)
    end
  end

  it "keeps no column for the reader's email address" do
    expect(described_class.column_names).to contain_exactly('id', 'user_id', 'document_id', 'view', 'created_at')
  end

  it "logs an error, without saying who the reader is, when the table isn't there" do
    allow(described_class).to receive(:create!).and_raise(ActiveRecord::StatementInvalid, 'no such table: pdf_openings')
    expect(Rails.logger).to receive(:error).with('PDF opening not recorded for document 123: ActiveRecord::StatementInvalid')
    expect(described_class.record(user: user, document_id: '123', view: 'linked')).to be_nil
  end

  describe '.delete_expired' do
    it 'deletes only the records more than a year old' do
      freeze_time do
        { 'old' => 1.year.ago - 1.second, 'one year' => 1.year.ago, 'new' => 1.day.ago }.each do |document_id, time|
          described_class.create!(user_id: 7, document_id: document_id, view: 'linked', created_at: time)
        end
        expect(described_class.delete_expired).to eq 1
        expect(described_class.pluck(:document_id)).to contain_exactly('one year', 'new')
      end
    end

    it 'is what the rake task runs' do
      Rails.application.load_tasks unless Rake::Task.task_defined?('pdf_openings:delete_expired')
      described_class.create!(user_id: 7, document_id: 'old', view: 'linked', created_at: 2.years.ago)
      expect { Rake::Task['pdf_openings:delete_expired'].execute }.to output(/deleted 1 records/).to_stdout
      expect(described_class.count).to eq 0
    end
  end

  it "keeps a deleted account's records, with only the account ID" do
    reader = User.create!(email: 'reader@example.edu', password: 'only-for-this-test')
    described_class.record(user: reader, document_id: '123', view: 'linked')
    expect { reader.destroy! }.not_to change(described_class, :count)
    expect(described_class.last.user_id).to eq reader.id
  end
end
