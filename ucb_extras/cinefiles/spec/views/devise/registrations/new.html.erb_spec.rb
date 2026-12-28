# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'devise/registrations/new', type: :view do
  before do
    allow(view).to receive_messages(resource: User.new, resource_name: :user, devise_mapping: Devise.mappings[:user])
    stub_template 'devise/shared/_links.html.erb' => ''
    render
  end

  it 'says what is recorded when a PDF is opened, and for how long' do
    expect(rendered).to have_css '#pdf-record-notice', text: 'we record your account number, the document and the time'
    expect(rendered).to have_css '#pdf-record-notice', text: 'for one year, and backup copies for up to six months after that'
    expect(PdfOpening::KEEP_FOR).to eq 1.year
  end

  it "doesn't promise that nothing is tracked" do
    expect(rendered).to have_text 'Apart from the record of the PDFs you open, we will not track'
    expect(rendered).not_to include 'We will not track'
  end
end
