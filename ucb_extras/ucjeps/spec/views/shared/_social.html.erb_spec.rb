# frozen_string_literal: true

require "rails_helper"

RSpec.describe "shared/_social", type: :view do
  subject(:image_url) do
    render partial: "shared/social"
    Nokogiri::HTML(rendered).at_css('meta[property="og:image"]')["content"]
  end

  let(:csid) { "12345678-abcd-4321-abcd" }

  around do |example|
    default_url = Rails.configuration.x.imageserver_url
    example.run
  ensure
    Rails.configuration.x.imageserver_url = default_url
  end

  context "with a record that has images" do
    before { assign(:document, SolrDocument.new("blob_ss" => [ csid, "456-def" ])) }

    it "links the first image on the UCJEPS image server by default" do
      Rails.configuration.x.imageserver_url = Imageserver.url_from(nil)
      expect(image_url).to eq "https://webapps.cspace.berkeley.edu/ucjeps/imageserver/blobs/#{csid}/derivatives/Medium/content"
    end

    it "uses the configured image server" do
      Rails.configuration.x.imageserver_url = "https://images.example.org/ucjeps/imageserver"
      expect(image_url).to eq "https://images.example.org/ucjeps/imageserver/blobs/#{csid}/derivatives/Medium/content"
    end
  end

  context "with a record that has no images" do
    before { assign(:document, SolrDocument.new("id" => "1")) }

    it "uses the site image" do
      expect(image_url).to eq "/site_image.jpg"
    end
  end
end
