# frozen_string_literal: true

require 'rails_helper'

RSpec.describe RequestHostname do
  def request_after(headers)
    seen = nil
    app = ->(env) { seen = env; [ 200, {}, [] ] }
    described_class.new(app).call(Rack::MockRequest.env_for('/', { 'HTTP_HOST' => 'portal.example.org' }.merge(headers)))
    ActionDispatch::Request.new(seen)
  end

  it 'ignores a hostname the client says was forwarded' do
    [ { 'HTTP_X_FORWARDED_HOST' => 'forged.example' }, { 'HTTP_FORWARDED' => 'host=forged.example' } ].each do |headers|
      request = request_after(headers)
      expect(request.host).to eq 'portal.example.org'
      expect(Rack::Request.new(request.env).host).to eq 'portal.example.org'
    end
  end

  it "keeps what the load balancer sends: the visitor's address, and that they used https" do
    request = request_after('HTTP_X_FORWARDED_PROTO' => 'https', 'HTTP_X_FORWARDED_PORT' => '443',
                            'HTTP_X_FORWARDED_FOR' => '192.0.2.1', 'REMOTE_ADDR' => '127.0.0.1')
    expect(request.base_url).to eq 'https://portal.example.org'
    expect(request.remote_ip).to eq '192.0.2.1'
  end

  it 'runs before everything else' do
    expect(Rails.application.middleware.first).to eq described_class
  end
end
