# frozen_string_literal: true

# Replaces Blacklight's own class, which always looks bookmarks up by Solr's id field.
# The Garden's records are known by objcsid_s (see SolrDocument.unique_key), so with
# Blacklight's version the Bookmarks page never finds any of them.
module Blacklight
  class BookmarksSearchBuilder < ::SearchBuilder
    # Limits the search to the bookmarked records
    def bookmarked(solr_parameters)
      solr_parameters[:fq] ||= []
      bookmarks = @scope.context.fetch(:bookmarks)
      return unless bookmarks

      document_ids = bookmarks.collect { |b| b.document_id.to_s }
      solr_parameters[:fq] += ["{!terms f=#{blacklight_config.document_model.unique_key}}#{document_ids.join(',')}"]
    end
    self.default_processor_chain += [:bookmarked]
  end
end
