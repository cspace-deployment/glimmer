# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationHelper, type: :helper do
  describe "#search_result_unique_label" do
    let(:document) { SolrDocument.new("determination_s" => "Quercus agrifolia Née") }

    it "names the record and its place in the results" do
      expect(helper.search_result_unique_label(document, 5, 2000)).to eq "Quercus agrifolia Née. 5 of 2,000 search results"
    end

    it "is only the name on the record's own page" do
      expect(helper.search_result_unique_label(document, nil)).to eq "Quercus agrifolia Née"
    end

    it "says when the name is missing" do
      expect(helper.search_result_unique_label(SolrDocument.new({}), nil)).to eq "unnamed specimen"
    end

    it "escapes the name once" do
      label = helper.search_result_unique_label(SolrDocument.new("determination_s" => 'Rosa "x" <b>'), nil)
      expect(helper.tag.a(aria: { label: label })).to include 'aria-label="Rosa &quot;x&quot; &lt;b&gt;"'
    end
  end

  describe "#render_alt_text" do
    it "names the specimen by its determination and accession number" do
      document = SolrDocument.new("determination_s" => "Quercus agrifolia Née", "accessionnumber_s" => "UC123456")
      expect(helper.render_alt_text(document)).to eq(
        "Image of University and Jepson Herbaria specimen: Quercus agrifolia Née, accession number UC123456."
      )
    end

    it "says when the name and accession number are missing" do
      expect(helper.render_alt_text(SolrDocument.new("id" => "1"))).to eq(
        "Image of University and Jepson Herbaria specimen: unnamed specimen, no accession number available."
      )
    end

    it "leaves the text to be escaped in the page" do
      document = SolrDocument.new("determination_s" => 'Quercus "x"')
      expect(helper.tag.img(alt: helper.render_alt_text(document))).to include "Quercus &quot;x&quot;"
    end
  end
end
