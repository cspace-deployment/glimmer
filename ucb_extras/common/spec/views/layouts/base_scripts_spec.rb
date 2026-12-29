# frozen_string_literal: true

require 'rails_helper'

# Each museum has its own copy of this layout. application.js uses import statements, so it runs
# only through the import map: as a plain script the browser rejects the whole file, and
# bookmarks, pop-ups and everything else that needs JavaScript stop working.
RSpec.describe 'layouts/blacklight/base' do
  let(:source) { Rails.root.join('app/views/layouts/blacklight/base.html.erb').read }

  it 'loads application.js through the import map' do
    expect(source).to include('<%= javascript_importmap_tags %>')
    expect(source).not_to match(/javascript_include_tag\s*\(?\s*["']application["']/)
  end

  it 'includes the element that tells focus.js where to put the focus' do
    expect(source).to include("render partial: 'shared/focus_mgmt'")
  end
end
