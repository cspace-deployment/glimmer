# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PdfLink do
  include ActiveSupport::Testing::TimeHelpers

  let(:key) { 'example-key-not-a-secret-just-for-the-tests' }
  let(:csid) { '0a1b2c3d-1111-2222-3333-444455556666' }
  let(:user) { User.new(id: 12345, email: 'reader@example.edu') }
  let(:unsigned) { "#{Rails.configuration.x.imageserver_url}/blobs/#{csid}/content/linked_pdf:" }
  let(:settings) { { kid: 'test-1', key: key } }

  before { allow(Rails.application.credentials).to receive(:pdf_link_signing).and_return(settings) }

  it "makes the signature in Serena's test vector" do
    expect(described_class.signature('example-key-not-a-secret', csid, 1791590400, 12345))
      .to eq 'pZqh6CO0MnUTOb6m_KMQtytCwTauTCXr5ZZb-5aGDWg'
  end

  describe '.url' do
    subject(:url) { described_class.url(csid, view: 'linked', user: user) }

    it 'signs the link for 15 minutes, with the account ID and never the email address' do
      freeze_time do
        address, query = url.split('?')
        values = Rack::Utils.parse_query(query)
        expect(address).to eq unsigned
        expect(values).to eq('exp' => 15.minutes.from_now.to_i.to_s, 'uid' => '12345', 'kid' => 'test-1',
          'sig' => described_class.signature(key, csid, 15.minutes.from_now.to_i, 12345))
        expect(values['sig']).to match(/\A[A-Za-z0-9_-]{43}\z/)
        expect(url).not_to match(/reader|@/)
      end
    end

    [ nil, {}, { kid: 'test-1' }, { kid: 'test-1', key: 'too-short' }, { kid: 'not a key ID', key: 'k' * 40 } ].each do |unusable|
      context "with #{unusable.inspect} in the credentials" do
        let(:settings) { unusable }

        it('leaves the link unsigned') { expect(url).to eq unsigned }
      end
    end
  end
end
