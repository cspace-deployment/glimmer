# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MapProvider do
  describe '.name_from' do
    it "uses the portal's own map when the value is unset, blank or unknown" do
      [ nil, '', '  ', 'berkley-mapper' ].each { |value| expect(described_class.name_from(value)).to eq 'leaflet' }
    end

    it 'uses the given map, whatever its case or surrounding spaces' do
      expect(described_class.name_from(' BerkeleyMapper ')).to eq 'berkeleymapper'
      expect(described_class.name_from('Leaflet')).to eq 'leaflet'
    end

    it "logs a value it doesn't know" do
      expect(Rails.logger).to receive(:warn).with(/berkley-mapper/)
      described_class.name_from('berkley-mapper')
    end
  end

  describe '.url_from' do
    let(:public_url) { 'https://berkeleymapper.berkeley.edu' }

    it "uses the public Berkeley Mapper when the value is unset or isn't a web address" do
      [ nil, '', 'mapper.example.org', 'javascript:alert(1)', "https://a.example\nhttps://b.example",
        'https://mapper.example.org/?a=b' ].each { |value| expect(described_class.url_from(value)).to eq public_url }
    end

    it 'uses the given address, without a trailing slash' do
      expect(described_class.url_from(' http://localhost:4173/ ')).to eq 'http://localhost:4173'
    end
  end

  it 'sets the configuration from the environment' do
    expect(Rails.configuration.x.map_provider).to eq described_class.name_from(ENV['MAP_PROVIDER'])
    expect(Rails.configuration.x.berkeley_mapper_url).to eq described_class.url_from(ENV['BERKELEY_MAPPER_URL'])
  end
end
