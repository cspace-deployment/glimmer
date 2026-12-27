# frozen_string_literal: true

require 'rails_helper'

# Only the museums that offer the downloads have the fields
if Rails.application.config.respond_to?(:csv_output_fields)
  RSpec.describe SearchSummary do
    around { |example| Dir.mktmpdir { |dir| @dir = dir; example.run } }

    let(:labels) { Rails.application.config.csv_output_fields }
    let(:group) { labels.keys[0] }
    let(:listed) { labels.keys[1] }
    let(:files) { ExportFiles.new(@dir) }
    let(:export) do
      instance_double(SearchExport).tap do |double|
        allow(double).to receive(:each_record)
          .and_yield({ group => 'Napa', listed => [ 'Basket', 'Tray' ] })
          .and_yield({ group => 'Napa', listed => [ "Bowl'); DROP TABLE records;--" ] })
          .and_yield({ listed => nil })
      end
    end

    it 'counts the records in each group and lists their values' do
      summary = described_class.find(described_class.create(export, group, [ listed ], files: files), files: files)
      expect(summary.headers).to eq [ "Summarizing on #{labels[group]}", 'Count', labels[listed] ]
      expect(summary.rows).to eq [ [ 'Napa', 2, "Basket | Tray,Bowl'); DROP TABLE records;--" ], [ '', 1, nil ] ]
      expect(summary.rows(limit: 1).length).to eq 1
      expect(CSV.parse(summary.to_csv).length).to eq 3
    end

    it "refuses a field the forms don't offer, before making a file" do
      [ [ 'x', [] ], [ group, [ 'a) AS b, (SELECT 1' ] ] ].each do |field, fields|
        expect { described_class.create(export, field, fields, files: files) }.to raise_error(ArgumentError)
      end
      expect(Dir.children(@dir)).to be_empty
    end
  end
end
