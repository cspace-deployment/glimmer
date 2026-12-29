# frozen_string_literal: true

require 'rails_helper'

# The fonts are in app/assets/fonts, so only an asset path such as url(Roboto/Roboto-Bold.ttf)
# finds them. Nothing serves /fonts/..., and the browser then quietly uses another font.
RSpec.describe 'Fonts in the stylesheet' do
  it 'are all found in the asset pipeline' do
    css = Rails.application.assets['application.css'].to_s
    urls = css.scan(/url\(["']?([^"')]+\.(?:ttf|otf|woff2?))/).flatten

    missing = urls.reject do |url|
      name = url[%r{\A/assets/(.+)-\h{64}\.\w+\z}, 1]
      name && Rails.application.assets["#{name}#{File.extname(url)}"]
    end

    expect(css).not_to be_empty
    expect(missing).to be_empty
  end
end
