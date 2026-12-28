# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CatalogController, type: :controller do
  describe 'GET pdf' do
    let(:user) { User.create!(email: 'reader@example.edu', password: 'only-for-this-test') }
    let(:document) { SolrDocument.new(id: '123', code_s: '0', pdf_ss: [ 'pdf-csid' ]) }
    let(:address) { "#{Rails.configuration.x.imageserver_url}/blobs/pdf-csid/content/linked_pdf:" }

    before do
      allow(controller).to receive(:search_service).and_return(instance_double(Blacklight::SearchService, fetch: document))
      allow(Rails.application.credentials).to receive(:pdf_link_signing).and_return({ kid: 'test-1', key: 'k' * 40 })
    end

    it 'has an address under the document' do
      expect(get: '/catalog/123/pdf/linked').to route_to(controller: 'catalog', action: 'pdf', id: '123', view: 'linked')
      expect(get: '/catalog/123/pdf/other').not_to route_to(controller: 'catalog', action: 'pdf', id: '123', view: 'other')
    end

    context 'when the reader is signed in' do
      before { sign_in user }

      it 'records the opening and redirects to a signed link' do
        expect { get :pdf, params: { id: '123', view: 'linked' } }.to change(PdfOpening, :count).by(1)
        expect(PdfOpening.last).to have_attributes(user_id: user.id, document_id: '123', view: 'linked')
        expect(response).to have_http_status(:found)
        expect(response.location).to start_with("#{address}?").and match(/[?&]uid=#{user.id}(&|\z)/).and include('&sig=')
        expect(response.location).not_to include('reader')
        expect(response.headers['Cache-Control']).to include 'no-store'
      end

      it "still opens the PDF when it can't be recorded" do
        allow(PdfOpening).to receive(:create!).and_raise(ActiveRecord::StatementInvalid, 'no such table: pdf_openings')
        get :pdf, params: { id: '123', view: 'linked' }
        expect(response.location).to start_with address
      end

      it "doesn't record a request for the headers only" do
        expect { head :pdf, params: { id: '123', view: 'linked' } }.not_to change(PdfOpening, :count)
      end

      context 'and the document has no PDF' do
        let(:document) { SolrDocument.new(id: '123') }

        it 'says not found and records nothing' do
          expect { get :pdf, params: { id: '123', view: 'linked' } }.not_to change(PdfOpening, :count)
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    it "sends a reader who isn't signed in to the document's page, and records nothing" do
      expect { get :pdf, params: { id: '123', view: 'linked' } }.not_to change(PdfOpening, :count)
      expect(response).to redirect_to('/catalog/123')
    end
  end
end
