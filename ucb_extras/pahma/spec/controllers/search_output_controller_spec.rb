# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SearchOutputController, type: :controller do
  include Devise::Test::ControllerHelpers
  render_views

  let(:item) do
    { 'Latitude' => 38.5, 'Longitude' => -122.25, 'Museum number' => '1-1',
      'Object name' => '</script><b>Basket</b>', 'Collection place' => 'Napa', 'Culture hierarchy' => nil }
  end

  describe 'GET make_map' do
    it 'maps the search in the link' do
      expect(MapSearch).to receive(:new).with({ 'q' => 'basket' }).and_return(instance_double(MapSearch, items: [ item ]))
      get :make_map, params: { solr_params: '{"q":"basket"}' }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Showing 1 record with a location').and include('"Museum number":"1-1"')
    end

    it "doesn't let a record's text end the script" do
      allow(MapSearch).to receive(:new).and_return(instance_double(MapSearch, items: [ item ]))
      get :make_map, params: { solr_params: '{}' }
      expect(response.body).not_to include('</script><b>')
    end

    it 'says so when nothing can be mapped' do
      allow(MapSearch).to receive(:new).and_return(instance_double(MapSearch, items: []))
      get :make_map, params: { solr_params: '{"q":"zzz"}' }
      expect(response.body).to include('None of these search results has a location to map')
    end

    it "refuses a link it can't read, without asking Solr" do
      expect(MapSearch).not_to receive(:new)
      [ nil, '', '{"f":{"objfcp', '["q"]', '"q"' ].each do |value|
        get :make_map, params: { solr_params: value }
        expect(response).to have_http_status(:bad_request)
      end
    end
  end
end
