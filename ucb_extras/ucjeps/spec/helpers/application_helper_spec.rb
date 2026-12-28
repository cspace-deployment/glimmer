# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationHelper, type: :helper do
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
