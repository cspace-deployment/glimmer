# frozen_string_literal: true

require 'rails_helper'

# The Garden's records are known by objcsid_s, not by Solr's id field.
RSpec.describe 'Looking up bookmarked records' do
  let(:config) { CatalogController.blacklight_config.deep_copy }
  let(:ids) { %w[made-up-1 made-up-2] }

  describe Blacklight::BookmarksSearchBuilder do
    it 'finds them by objcsid_s' do
      bookmarks = ids.map { |id| Bookmark.new(document_id: id) }
      service = Blacklight::SearchService.new(config: config, search_builder_class: described_class, bookmarks: bookmarks)

      solr_parameters = {}
      service.search_builder.bookmarked(solr_parameters)

      expect(solr_parameters[:fq]).to eq ['{!terms f=objcsid_s}made-up-1,made-up-2']
    end
  end

  describe Blacklight::SearchService do
    it 'asks for the IDs it was given when it fetches several records' do
      repository = instance_double(Blacklight::Solr::Repository)
      allow(config).to receive(:repository).and_return(repository)
      query = nil
      allow(repository).to receive(:find_many) do |search|
        query = search.to_hash
        instance_double(Blacklight::Solr::Response, documents: [])
      end

      described_class.new(config: config).fetch(ids)

      expect(query.to_s).to include('objcsid_s', *ids)
    end
  end
end
