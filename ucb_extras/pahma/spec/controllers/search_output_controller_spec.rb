# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SearchOutputController, type: :controller do
  include Devise::Test::ControllerHelpers
  render_views

  let(:item) do
    { 'Latitude' => 38.5, 'Longitude' => -122.25, 'Museum number' => '1-1',
      'Object name' => '</script><b>Basket</b>', 'Collection place' => 'Napa', 'Culture hierarchy' => nil }
  end

  before { allow(Rails.configuration.x).to receive(:map_provider).and_return('leaflet') }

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

  it "doesn't offer Berkeley Mapper's files when the portal's own map is in use" do
    get :berkeley_mapper_records, params: { search: BerkeleyMapper.sign({}) }
    expect(response).to have_http_status(:not_found)
    get :berkeley_mapper_settings
    expect(response).to have_http_status(:not_found)
  end

  context 'with Berkeley Mapper' do
    before { allow(Rails.configuration.x).to receive(:map_provider).and_return('berkeleymapper') }

    it 'opens it with a link to the search in the link' do
      allow(MapSearch).to receive(:new).with({ 'q' => 'basket' }).and_return(instance_double(MapSearch, any?: true))
      get :make_map, params: { solr_params: '{"q":"basket"}' }
      expect(response.location).to start_with "#{Rails.configuration.x.berkeley_mapper_url}/index.html?"
      files = Rack::Utils.parse_query(URI(response.location).query)
      expect(files['configfile']).to eq berkeley_mapper_settings_url
      records = URI(files['tabfile'])
      expect(records.path).to eq berkeley_mapper_records_path
      expect(BerkeleyMapper.verify(Rack::Utils.parse_query(records.query)['search'])).to eq('q' => 'basket')
    end

    it 'says so, without opening it, when nothing can be mapped' do
      allow(MapSearch).to receive(:new).and_return(instance_double(MapSearch, any?: false))
      get :make_map, params: { solr_params: '{"q":"zzz"}' }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('None of these search results has a location to map')
      expect(response.body).not_to include('id="map"')
    end

    it 'gives it the records of a signed search' do
      expect(MapSearch).to receive(:new).with({ 'q' => 'basket' }).and_return(instance_double(MapSearch, items: [ item ]))
      get :berkeley_mapper_records, params: { search: BerkeleyMapper.sign({ 'q' => 'basket' }) }
      expect(response.media_type).to eq 'text/tab-separated-values'
      expect(response.headers['Cache-Control']).to include 'no-store'
      expect(response.body.lines.length).to eq 2
    end

    it "refuses a search that isn't signed, without asking Solr" do
      expect(MapSearch).not_to receive(:new)
      [ nil, '{"q":"basket"}' ].each do |value|
        get :berkeley_mapper_records, params: { search: value }
        expect(response).to have_http_status(:not_found)
      end
    end

    it 'gives it settings that name every column of the records' do
      get :berkeley_mapper_settings
      expect(response.media_type).to eq 'application/xml'
      settings = Nokogiri::XML(response.body)
      expect(settings.errors).to be_empty
      expect(settings.xpath('//concept/@alias').map(&:value)).to eq BerkeleyMapper::COLUMNS.keys
      expect(settings.at_xpath('//linkback/@linkurl').value).to eq "#{root_url}catalog/${Record ID}"
      expect(settings.xpath('//concept/@datatype').map(&:value)).to include(settings.at_xpath('//colors/@fieldname').value)
    end
  end
end
