# frozen_string_literal: true

require 'rails_helper'

# Only the museums that offer the downloads have the controller and the fields
if Rails.application.config.respond_to?(:csv_output_fields)
  RSpec.describe SearchOutputController, type: :controller do
    include Devise::Test::ControllerHelpers
    render_views

    let(:labels) { Rails.application.config.csv_output_fields }
    let(:group) { labels.keys[0] }
    let(:listed) { labels.keys[1] }
    let(:unticked) { labels.keys[2] }
    let(:records) { [ { group => '<script>alert(1)</script>', listed => %w[Basket Tray] } ] }

    before do
      allow_any_instance_of(SearchExport).to receive(:each_record) { |_, _fields, &block| records.each(&block) }
    end

    it 'sends a CSV of the ticked fields' do
      post :download_csv, params: { solr_params: '{"q":"basket"}', group => '1', listed => '1', unticked => '0' }
      rows = CSV.parse(response.body, headers: true)
      expect(rows.headers).to contain_exactly('Query parameters', labels[group], labels[listed])
      expect(rows.to_a.last).to include('', '<script>alert(1)</script>', '["Basket", "Tray"]')
    end

    it "refuses a field the forms don't offer" do
      expect_any_instance_of(SearchExport).not_to receive(:each_record)
      post :download_csv, params: { solr_params: '{}', 'x TEXT); --' => '1' }
      expect(response).to have_http_status(:bad_request)
      post :make_summary, params: { solr_params: '{}', summary_field: group, other_s: '1' }
      expect(response).to have_http_status(:bad_request)
      post :make_summary, params: { solr_params: '{}', summary_field: 'x' }
      expect(response).to have_http_status(:bad_request)
    end

    it "refuses a search it can't read" do
      [ :download_csv, :make_summary ].each do |action|
        post action, params: { solr_params: '{"q"', summary_field: group }
        expect(response).to have_http_status(:bad_request)
      end
    end

    it 'shows a summary with its values escaped and no path, then sends it by ID' do
      post :make_summary, params: { solr_params: '{"q":"basket"}', summary_field: group, listed => '1' }
      expect(response.body).to include('&lt;script&gt;alert(1)').and include('Basket | Tray')
      expect(response.body).not_to include('<script>alert(1)')
      expect(response.body).not_to include('summary_database_path')
      id = response.body[/summary_id=(\h{8}-[\h-]{27})"/, 1]
      get :download_summary, params: { summary_id: id }
      expect(CSV.parse(response.body).last).to eq [ '<script>alert(1)</script>', '1', 'Basket | Tray' ]
    end

    it 'asks for a field to summarize on when none was chosen' do
      post :make_summary, params: { solr_params: '{"q":"basket"}', summary_field: '' }
      expect(response).to redirect_to(summary_fields_form_path(solr_params: '{"q":"basket"}'))
    end

    it 'refuses an unknown ID or a path' do
      [ nil, SecureRandom.uuid, '../../db/development.sqlite3', Rails.root.join('db/test.sqlite3').to_s ].each do |id|
        get :download_summary, params: { summary_id: id, summary_database_path: 'db/test.sqlite3' }
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
