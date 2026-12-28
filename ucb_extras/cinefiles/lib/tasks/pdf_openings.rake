# frozen_string_literal: true

namespace :pdf_openings do
  desc 'Delete the records of who opened Cinefiles PDFs that are more than a year old (HMP-537); cron runs it daily'
  task delete_expired: :environment do
    puts "#{Time.current.iso8601} pdf_openings: deleted #{PdfOpening.delete_expired} records more than a year old"
  end
end
