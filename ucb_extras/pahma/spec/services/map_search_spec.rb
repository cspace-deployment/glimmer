# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MapSearch do
  def solr_params(search)
    described_class.new(search).solr_params
  end

  def stub_solr(*documents)
    response = instance_double(Blacklight::Solr::Response, documents: documents.map { |d| SolrDocument.new(d) })
    allow_any_instance_of(Blacklight::Solr::Repository).to receive(:search).and_return(response)
  end

  describe '#solr_params' do
    subject(:request) { solr_params('q' => 'basket') }

    it 'asks for only the fields the map shows' do
      expect(request[:fl]).to eq 'id,objmusno_s,objname_s,objfcp_s,objculturetree_ss,objfcpgeoloc_p'
    end

    it 'asks for at most 2,000 records, whatever page the visitor was on' do
      request = solr_params('q' => 'basket', 'page' => '7', 'per_page' => '100')
      expect(request).to include('rows' => 2000, 'start' => 0)
    end

    it 'asks for only records with a location' do
      expect(request[:fq]).to include('objfcpgeoloc_p:[* TO *]')
    end

    it 'asks for no facet counts or statistics' do
      expect(request.keys.grep(/facet\.|stats/)).to be_empty
      expect(request[:facet]).to be false
    end

    it 'keeps the search words when the link has no search_field' do
      expect(request.to_s).to include('basket')
    end

    it 'keeps the filters' do
      request = solr_params('f' => { 'objfcptree_ss' => [ 'Africa' ], 'objculturetree_ss' => [ 'Hausa' ] })
      expect(request[:fq]).to include('{!term f=objfcptree_ss}Africa', '{!term f=objculturetree_ss}Hausa')
    end

    it "can't be made to change the other Solr parameters" do
      request = solr_params('q' => 'basket&rows=1000000&fl=*', 'rows' => '1000000', 'fl' => '*')
      expect(request).to include('rows' => 2000)
      expect(request[:fl]).not_to include('*')
    end
  end

  describe '#items' do
    it 'returns what the map shows for each record' do
      stub_solr('id' => 'abc', 'objmusno_s' => '1-1', 'objname_s' => 'Basket', 'objfcp_s' => 'Napa', 'objculturetree_ss' => %w[A B],
                'objfcpgeoloc_p' => '38.5,-122.25')
      expect(described_class.new({}).items).to eq [ {
        'Latitude' => 38.5, 'Longitude' => -122.25, 'Record ID' => 'abc', 'Museum number' => '1-1', 'Object name' => 'Basket',
        'Collection place' => 'Napa', 'Culture hierarchy' => 'A / B'
      } ]
    end

    it "leaves out a record whose location can't be read" do
      stub_solr({ 'objmusno_s' => '1-1', 'objfcpgeoloc_p' => 'unknown' }, { 'objmusno_s' => '1-2' })
      expect(described_class.new({}).items).to eq []
    end

    it 'asks Solr once' do
      response = instance_double(Blacklight::Solr::Response, documents: [])
      expect_any_instance_of(Blacklight::Solr::Repository).to receive(:search).once.and_return(response)
      described_class.new({ 'q' => 'basket' }).items
    end
  end

  describe '#any?' do
    [ [ 3, true ], [ 0, false ] ].each do |total, answer|
      it "is #{answer} when #{total} records have a location, without asking Solr for them" do
        expect_any_instance_of(Blacklight::Solr::Repository).to receive(:search) do |_, params:|
          expect(params).to include(rows: 0)
          expect(params[:fq]).to include('objfcpgeoloc_p:[* TO *]')
          instance_double(Blacklight::Solr::Response, total: total)
        end
        expect(described_class.new({ 'q' => 'basket' }).any?).to be answer
      end
    end
  end
end
