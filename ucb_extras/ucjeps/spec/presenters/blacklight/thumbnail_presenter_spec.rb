# frozen_string_literal: true

require "rails_helper"

RSpec.describe Blacklight::ThumbnailPresenter do
  subject(:thumbnail) { described_class.new(document, view_context, config).render }

  let(:view_context) { ActionController::Base.new.view_context }
  let(:config) { Blacklight::OpenStructWithHashAccess.new(thumbnail_field: "blob_ss") }
  let(:document) { SolrDocument.new("blob_ss" => [ "123-abc", "456-def" ]) }

  around do |example|
    default_url = Rails.configuration.x.imageserver_url
    example.run
  ensure
    Rails.configuration.x.imageserver_url = default_url
  end

  it "loads the first image from the UCJEPS image server by default" do
    Rails.configuration.x.imageserver_url = Imageserver.url_from(nil)
    expect(thumbnail).to include 'src="https://webapps.cspace.berkeley.edu/ucjeps/imageserver/blobs/123-abc/derivatives/Medium/content"'
  end

  it "uses the configured image server" do
    Rails.configuration.x.imageserver_url = "https://images.example.org/ucjeps/imageserver"
    expect(thumbnail).to include 'src="https://images.example.org/ucjeps/imageserver/blobs/123-abc/derivatives/Medium/content"'
  end
end
