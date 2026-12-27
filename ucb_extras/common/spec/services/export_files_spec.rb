# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ExportFiles do
  around { |example| Dir.mktmpdir { |dir| @dir = dir; example.run } }

  let(:files) { described_class.new(File.join(@dir, 'exports')) }

  it 'finds a file by its ID' do
    id, path = files.create('db')
    File.write(path, 'x')
    expect(files.find(id, 'db')).to eq path
    expect(files.find(id, 'csv')).to be_nil
  end

  it 'refuses anything that is not one of its IDs' do
    _, path = files.create('db')
    File.write(path, 'x')
    File.write(File.join(@dir, 'other.db'), 'x')
    [ nil, '', '../other', path.to_s, "#{SecureRandom.uuid}\n../other", SecureRandom.uuid, [ 'x' ] ].each do |id|
      expect(files.find(id, 'db')).to be_nil
    end
  end

  it 'deletes old files when it makes a new one' do
    _, old = files.create('csv')
    File.write(old, 'x')
    File.utime(1.day.ago.to_time, 1.day.ago.to_time, old)
    files.create('csv')
    expect(old).not_to exist
  end
end
