# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ApplicationHelper, type: :helper do
  describe '#search_result_unique_label' do
    let(:document) { SolrDocument.new('canonicalName_s' => 'Rosa chinensis') }

    it 'names the record and its place in the results' do
      expect(helper.search_result_unique_label(document, 5, 2000)).to eq 'Rosa chinensis. 5 of 2,000 search results'
    end

    it "is only the name on the record's own page" do
      expect(helper.search_result_unique_label(document, nil)).to eq 'Rosa chinensis'
    end

    it 'says when the name is missing' do
      expect(helper.search_result_unique_label(SolrDocument.new({}), nil)).to eq 'unnamed plant'
    end

    it 'escapes the name once' do
      label = helper.search_result_unique_label(SolrDocument.new('canonicalName_s' => 'Rosa "x" <b>'), nil)
      expect(helper.tag.a(aria: { label: label })).to include 'aria-label="Rosa &quot;x&quot; &lt;b&gt;"'
    end
  end
end
