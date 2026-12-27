# frozen_string_literal: true

require "csv"

# The CSV and summary downloads of a search's results. A museum offers them by
# including this in its SearchOutputController, adding the routes, and listing
# the fields in config.csv_output_fields.
module SearchDownloads
  extend ActiveSupport::Concern

  SUMMARY_ROWS_SHOWN = 500

  included do
    # Every action that runs a search needs one, including any a museum adds
    before_action :require_search_params, except: [ :csv_output_fields_form, :summary_fields_form, :download_summary ]
    before_action :require_known_fields, only: [ :download_csv, :make_summary ]
  end

  def csv_output_fields_form
    respond_to do |format|
      format.html
    end
  end

  def summary_fields_form
    respond_to do |format|
      format.html
    end
  end

  def download_csv
    export = SearchExport.new(@search_params)
    id, path = ExportFiles.new.create("csv")

    CSV.open(path, "w") do |csv|
      csv << [ "Query parameters", *@fields.map { |field| output_fields[field] } ]
      csv << [ export.description, *@fields.map { "" } ]
      export.each_record(@fields) { |record| csv << [ "", *@fields.map { |field| record[field] } ] }
    end

    send_file(path, filename: "query_results_#{id.first(8)}.csv", type: "text/csv")
  end

  def make_summary
    summary_field = params[:summary_field]
    if summary_field.blank?
      return redirect_to summary_fields_form_path(solr_params: params[:solr_params]), alert: "Select a field to summarize on."
    end
    return head :bad_request unless output_field?(summary_field)

    @summary_id = SearchSummary.create(SearchExport.new(@search_params), summary_field, @fields)
    @summary = SearchSummary.find(@summary_id)
    @rows = @summary.rows(limit: SUMMARY_ROWS_SHOWN)

    respond_to do |format|
      format.html
    end
  end

  def download_summary
    summary = SearchSummary.find(params[:summary_id])
    return head :not_found if summary.nil?

    send_data(summary.to_csv, filename: "stats_#{Time.current.localtime.strftime('%Y-%m-%d_%H-%M-%S')}.csv", type: "text/csv")
  end

  private

  # The results page's search. Refused if the link was cut short or altered.
  def require_search_params
    @search_params = JSON.parse(params[:solr_params].to_s)
    head :bad_request unless @search_params.is_a?(Hash)
  rescue JSON::ParserError
    head :bad_request
  end

  # The fields ticked on the form. Refused if any isn't one the form offers.
  def require_known_fields
    @fields = request.request_parameters.except("summary_field", "solr_params").select { |_, value| value == "1" }.keys
    head :bad_request unless @fields.all? { |field| output_field?(field) }
  end

  def output_field?(field)
    field.is_a?(String) && output_fields.key?(field)
  end

  def output_fields
    Rails.application.config.csv_output_fields
  end
end
