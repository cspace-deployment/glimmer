# frozen_string_literal: true

# One row each time a signed-in reader opens a Cinefiles PDF: the reader's account ID, the document, how it was opened
# and when. Cinefiles needs this because the PDFs are copyrighted (HMP-537). Never the reader's email address.
#
# view is "inline" (the viewer on the document's page, which opens the PDF as soon as the page loads) or "linked"
# ("view full size in new window").
#
# Rows are kept for one year, as the sign-up page promises. The rake task pdf_openings:delete_expired, run every day by
# cron, deletes the older ones. Rows of a deleted account stay, with only the account ID.
class PdfOpening < ApplicationRecord
  KEEP_FOR = 1.year

  # Never stops the reader: if the row can't be saved, for example because the table hasn't been created on this server,
  # it logs an error and the PDF still opens. The log line doesn't say who the reader is.
  def self.record(user:, document_id:, view:)
    create!(user_id: user.id, document_id: document_id, view: view)
  rescue ActiveRecord::ActiveRecordError => e
    Rails.logger.error("PDF opening not recorded for document #{document_id}: #{e.class}")
    nil
  end

  # Deletes the rows older than KEEP_FOR and returns how many there were.
  def self.delete_expired
    where(created_at: ...KEEP_FOR.ago).delete_all
  end
end
