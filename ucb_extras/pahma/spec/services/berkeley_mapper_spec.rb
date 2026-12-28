# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BerkeleyMapper do
  include ActiveSupport::Testing::TimeHelpers

  let(:search) { { 'q' => 'basket', 'f' => { 'objfcptree_ss' => [ 'Africa' ] } } }

  it 'opens Berkeley Mapper with the addresses of both files' do
    url = URI(described_class.map_url(records_url: 'https://p.example/r?search=a&b', settings_url: 'https://p.example/s'))
    expect(url.to_s).to start_with "#{Rails.configuration.x.berkeley_mapper_url}/index.html?"
    expect(Rack::Utils.parse_query(url.query)).to eq(
      'tabfile' => 'https://p.example/r?search=a&b', 'configfile' => 'https://p.example/s'
    )
  end

  describe 'the signed search' do
    it 'comes back unchanged' do
      expect(described_class.verify(described_class.sign(search))).to eq search
    end

    it 'is refused if it was altered or is missing' do
      token = described_class.sign(search)
      [ nil, '', 'x', token.sub(/\A./) { |c| c == 'A' ? 'B' : 'A' }, "#{token}0" ].each do |value|
        expect(described_class.verify(value)).to be_nil
      end
    end

    it 'expires' do
      token = described_class.sign(search)
      travel(described_class::LINK_LIFETIME - 1.minute) { expect(described_class.verify(token)).to eq search }
      travel(described_class::LINK_LIFETIME + 1.minute) { expect(described_class.verify(token)).to be_nil }
    end
  end

  describe '.records_file' do
    it 'has a header, then a line for each record' do
      item = { 'Latitude' => 38.5, 'Longitude' => -122.25, 'Record ID' => 'abc', 'Museum number' => '1-1',
               'Object name' => "a \"big\"\tbasket\nand lid", 'Collection place' => 'Napa', 'Culture hierarchy' => nil }
      rows = CSV.parse(described_class.records_file([ item ]), col_sep: "\t")
      expect(rows).to eq [ described_class::COLUMNS.keys, [ '1-1', 'a "big" basket and lid', 'Napa', '', 'abc', '38.5', '-122.25' ] ]
    end
  end
end
