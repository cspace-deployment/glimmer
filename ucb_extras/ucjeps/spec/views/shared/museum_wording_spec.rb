# frozen_string_literal: true

require "rails_helper"

# The UCJEPS portal was copied from the UC Botanical Garden's
RSpec.describe "UCJEPS wording in the shared views", type: :view do
  let(:page) { Nokogiri::HTML(rendered) }
  let(:garden_wording) { /botanical ?garden|botgarden|ucbgarden/i }

  def meta(property)
    page.at_css("meta[property=\"#{property}\"]")&.[]("content")
  end

  describe "shared/_social" do
    context "with a record" do
      let(:fields) do
        {
          "id" => "42",
          "determination_s" => 'Quercus "agrifolia" Née',
          "accessionnumber_s" => "UC123456",
          "blob_ss" => [ "123-abc" ]
        }
      end

      before do
        assign(:document, SolrDocument.new(fields))
        render partial: "shared/social"
      end

      it "describes the record with UCJEPS's Solr fields" do
        expect(meta("og:title")).to eq 'Quercus "agrifolia" Née'
        expect(meta("og:description")).to eq "University and Jepson Herbaria specimen, accession number UC123456"
        expect(meta("twitter:image:alt")).to eq 'Image of Quercus "agrifolia" Née in the University and Jepson Herbaria collection.'
      end

      it "links to the record on the portal's own host" do
        expect(meta("og:url")).to eq "http://test.host/catalog/42"
      end

      it "doesn't mention the Botanical Garden" do
        expect(rendered.gsub(%r{https://webapps\S+}, "")).not_to match garden_wording
      end
    end

    context "without a record" do
      before { render partial: "shared/social" }

      it "describes the portal" do
        expect(meta("og:url")).to eq "http://test.host/"
        expect(meta("og:title")).to eq "University and Jepson Herbaria collection"
        expect(meta("og:creator")).to eq "University and Jepson Herbaria"
      end

      it "doesn't mention the Botanical Garden" do
        expect(rendered).not_to match garden_wording
      end
    end
  end

  describe "shared/_footer" do
    before { render partial: "shared/footer" }

    it "links to the Herbaria's website, with their logo and address" do
      logo = page.at_css('a[href="https://herbaria.berkeley.edu/"] img')
      expect(logo["src"]).to eq "/herbaria-logo.png"
      expect(Rails.public_path.join("herbaria-logo.png")).to exist
      expect(rendered).to include "1001 Valley Life Sciences Building"
    end

    it "has no Botanical Garden wording or placeholders" do
      expect(rendered).not_to match garden_wording
      expect(rendered).not_to match(/lorem|ipsum|Centennial/i)
      expect(page.css('a[href="#"]')).to be_empty
    end
  end

  it "names UCJEPS in the page titles" do
    expect(I18n.t("blacklight.application_name")).to eq "University and Jepson Herbaria"
  end
end
