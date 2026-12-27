# frozen_string_literal: true

# Short-lived files for the CSV and summary downloads. They're kept outside
# public/, so only the portal can serve them. The browser is given a random ID,
# never a path.
class ExportFiles
  ID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/
  MAX_AGE = 2.hours

  def initialize(directory = Rails.root.join("tmp/search_exports"))
    @directory = Pathname(directory)
  end

  # @return [Array(String, Pathname)] a new ID, and the path to write to
  def create(extension)
    FileUtils.mkdir_p(directory, mode: 0o700)
    delete_old
    id = SecureRandom.uuid
    [ id, path(id, extension) ]
  end

  # @return [Pathname, nil] nil if the ID isn't one of ours, or the file is gone
  def find(id, extension)
    return unless id.is_a?(String) && id.match?(ID)

    file = path(id, extension)
    file if file.file?
  end

  private

  attr_reader :directory

  def path(id, extension)
    directory.join("#{id}.#{extension}")
  end

  def delete_old
    directory.children.each do |file|
      file.delete if file.file? && file.mtime < MAX_AGE.ago
    rescue Errno::ENOENT
      next # another request deleted it first
    end
  end
end
