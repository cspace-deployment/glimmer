# frozen_string_literal: true

require 'rails_helper'

# Only the museums that offer the downloads have the fields
if Rails.application.config.respond_to?(:csv_output_fields)
  RSpec.describe SearchExport do
    def request(search, fields = [ 'a_s' ])
      described_class.new(search).solr_params(fields)
    end

    let(:labels) { Rails.application.config.csv_output_fields }
    let(:field) { labels.keys[0] }

    describe '#solr_params' do
      let(:facet) do
        CatalogController.blacklight_config.facet_fields.values.find { |f| f.field.to_s.end_with?('_s', '_ss') && !f.query && !f.range }.key
      end

      it 'keeps the search words and filters, as the results page does' do
        params = request('q' => 'basket', 'f' => { facet => [ 'Africa' ] })
        expect(params.to_s).to include('basket')
        expect(params[:fq]).to include(a_string_matching(/\A\{!term f=#{facet}[ }].*Africa\z/))
      end

      it "can't be made to change the other Solr parameters" do
        params = request('q' => 'basket&rows=1&fl=*', 'rows' => '1', 'fl' => '*', 'sort' => 'x', 'shards' => 'example.org')
        expect(params).to include('rows' => SearchExport::PAGE_SIZE, 'fl' => 'id,a_s', 'sort' => 'score desc, id asc')
        expect(params).not_to have_key('shards')
      end
    end

    describe '#each_record' do
      it 'reads every page' do
        pages = { '*' => [ 'a', [ { 'id' => '1' } ] ], 'a' => [ 'b', [ { 'id' => '2' } ] ], 'b' => [ 'b', [] ] }
        allow_any_instance_of(Blacklight::Solr::Repository).to receive(:search) do |_, params:|
          cursor, docs = pages.fetch(params[:cursorMark])
          { 'response' => { 'docs' => docs }, 'nextCursorMark' => cursor }
        end
        records = []
        described_class.new({ 'q' => 'x' }).each_record([ 'a_s' ]) { |record| records << record['id'] }
        expect(records).to eq %w[1 2]
      end
    end

    describe '#description' do
      it 'names the parts of the search' do
        search = { 'search_field' => 'text', 'q' => 'basket', 'f' => { field => [ 'Napa' ], 'unlisted_s' => [ 'x' ] },
                   'range' => { 'some_year' => { 'begin' => '1900', 'end' => '1910' } } }
        expect(described_class.new(search).description.lines.map(&:chomp))
          .to match [ / : basket\z/, "#{labels[field]} : Napa", 'unlisted_s : x', 'some_year : 1900 to 1910' ]
      end
    end
  end
end
