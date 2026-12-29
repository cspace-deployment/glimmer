# frozen_string_literal: true
class CatalogController < ApplicationController
  include BlacklightAdvancedSearch::Controller

  include Blacklight::Catalog
  include BlacklightRangeLimit::ControllerOverride

  configure_blacklight do |config|
    # default advanced config values
    config.advanced_search ||= Blacklight::OpenStructWithHashAccess.new
    # config.advanced_search[:qt] ||= 'advanced'
    config.advanced_search[:url_key] ||= 'advanced'
    config.advanced_search[:query_parser] ||= 'edismax'
    config.advanced_search[:form_solr_parameters] ||= {}

    config.skip_link_component = SkipLinkComponent
    config.skip_link_item_component = Blacklight::SkipLinkItemComponent

    config.bootstrap_version = 4

    config.index.constraints_component = ConstraintsComponent
    config.index.document_component = DocumentComponent
    config.index.dropdown_component = System::DropdownComponent
    config.index.facet_group_component = Response::FacetGroupComponent
    config.index.search_bar_component = SearchBarComponent
    config.index.title_component = DocumentTitleComponent
    config.index.thumbnail_component = Document::ThumbnailComponent
    config.index.thumbnail_presenter = Blacklight::ThumbnailPresenter

    config.view.gallery(document_component: Blacklight::Gallery::DocumentComponent)
    # config.view.masonry(document_component: Blacklight::Gallery::DocumentComponent)
    # config.view.slideshow(document_component: Blacklight::Gallery::SlideshowComponent)
    config.show.tile_source_field = :content_metadata_image_iiif_info_ssm
    config.show.partials.insert(1, :openseadragon)

    config.show.document_component = DocumentComponent
    config.show.metadata_component = Show::DocumentMetadataComponent
    config.show.show_tools_component = Document::ShowToolsComponent
    config.show.title_component = DocumentTitleComponent

    # disable these three document action until we have resources to configure them to work
    config.show.document_actions.delete(:citation)
    config.show.document_actions.delete(:sms)
    config.show.document_actions.delete(:email)

    config.add_results_document_tool(:bookmark, component: Document::BookmarkComponent, if: :render_bookmarks_control?)

    config.add_results_collection_tool(:sort_widget)
    config.add_results_collection_tool(:per_page_widget)
    config.add_results_collection_tool(:view_type_group)

    config.add_show_tools_partial(:bookmark, component: Document::BookmarkComponent, if: :render_bookmarks_control?)
    config.add_nav_action(:bookmark, partial: 'blacklight/nav/bookmark', if: :render_bookmarks_control?)
    config.add_nav_action(:search_history, partial: 'blacklight/nav/search_history')

    # solr path which will be added to solr base url before the other solr params.
    config.solr_path = 'select'
    config.document_solr_path = 'select'

    # items to show per page, each number in the array represent another option to choose from.
    #config.per_page = [10,20,50,100]

    ## Class for sending and receiving requests from a search index
    # config.repository_class = Blacklight::Solr::Repository
    #
    ## Class for converting Blacklight's url parameters to into request parameters for the search index
    # config.search_builder_class = ::SearchBuilder
    #
    ## Model that maps search index responses to the blacklight response model
    # config.response_model = Blacklight::Solr::Response

    ## Default parameters to send to solr for all search-like requests. See also SearchBuilder#processed_parameters
    #
    # UCB customizations to support existing Solr cores
    config.default_solr_params = {
        'rows': 10,
        'facet.mincount': 1,
        'q.alt': '*:*',
        'defType': 'edismax',
        'df': 'text',
        'q.op': 'AND',
        'q.fl': '*,score'
    }

    # solr path which will be added to solr base url before the other solr params.
    #config.solr_path = 'select'

    # items to show per page, each number in the array represent another option to choose from.
    #config.per_page = [10,20,50,100]

    ## Default parameters to send on single-document requests to Solr. These settings are the Blackligt defaults (see SearchHelper#solr_doc_params) or
    ## parameters included in the Blacklight-jetty document requestHandler.
    #
    config.default_document_solr_params = {
        qt: 'document',
        #  ## These are hard-coded in the blacklight 'document' requestHandler
        #  # fl: '*',
        #  # rows: 1,
        # UCB customization: this is needed for our Solr4 services
        q: '{!term f=objcsid_s v=$objcsid_s}'
        # q: '{!term f=id v=$id}'
    }

    # solr field configuration for search results/index views
    # UCB customization: list of blobs is hardcoded for both index and show displays
    #{index_title}
    config.index.thumbnail_field = 'blob_ss'

    # solr field configuration for document/show views
    #{show_title}
    config.show.thumbnail_field = 'blob_ss'
    config.show.catalogcard_field = 'card_ss'

    # solr fields that will be treated as facets by the blacklight application
    #   The ordering of the field names is the order of the display
    #
    # Setting a limit will trigger Blacklight's 'more' facet values link.
    # * If left unset, then all facet values returned by solr will be displayed.
    # * If set to an integer, then "f.somefield.facet.limit" will be added to
    # solr request, with actual solr request being +1 your configured limit --
    # you configure the number of items you actually want _displayed_ in a page.
    # * If set to 'true', then no additional parameters will be sent to solr,
    # but any 'sniffed' request limit parameters will be used for paging, with
    # paging at requested limit -1. Can sniff from facet.limit or
    # f.specific_field.facet.limit solr request params. This 'true' config
    # can be used if you set limits in :default_solr_params, or as defaults
    # on the solr side in the request handler itself. Request handler defaults
    # sniffing requires solr requests to be made with "echoParams=all", for
    # app code to actually have it echo'd back to see it.
    #
    # :show may be set to false if you don't want the facet to be drawn in the
    # facet bar
    #
    # set :index_range to true if you want the facet pagination view to have facet prefix-based navigation
    #  (useful when user clicks "more" on a large facet and wants to navigate alphabetically across a large set of results)
    # :index_range can be an array or range of prefixes that will be used to create the navigation (note: It is case sensitive when searching values)

    #config.add_facet_field 'example_query_facet_field', label: 'Publish Date', :query => {
    #   :years_5 => { label: 'within 5 Years', fq: "pub_date:[#{Time.zone.now.year - 5 } TO *]" },
    #   :years_10 => { label: 'within 10 Years', fq: "pub_date:[#{Time.zone.now.year - 10 } TO *]" },
    #   :years_25 => { label: 'within 25 Years', fq: "pub_date:[#{Time.zone.now.year - 25 } TO *]" }
    #}


    # Have BL send all facet field names to Solr, which has been the default
    # previously. Simply remove these lines if you'd rather use Solr request
    # handler defaults, or have no facets.
    config.add_facet_fields_to_solr_request!

    # solr fields to be displayed in the index (search results) view
    #   The ordering of the field names is the order of the display

    # "fielded" search configuration. Used by pulldown among other places.
    # For supported keys in hash, see rdoc for Blacklight::SearchFields
    #
    # Search fields will inherit the :qt solr request handler from
    # config[:default_solr_parameters], OR can specify a different one
    # with a :qt key/value. Below examples inherit, except for subject
    # that specifies the same :qt as default for our own internal
    # testing purposes.
    #
    # The :key is what will be used to identify this BL search field internally,
    # as well as in URLs -- so changing it after deployment may break bookmarked
    # urls.  A display label will be automatically calculated from the :key,
    # or can be specified manually to be different.

    # This one uses all the defaults set by the solr request handler. Which
    # solr request handler? The one set in config[:default_solr_parameters][:qt],
    # since we aren't specifying it otherwise.

    # UCB Customizations to use existing "catchall" field called text
    config.add_search_field 'text', label: 'Any field'
    # Now we see how to over-ride Solr request handler defaults, in this
    # case for a BL "search field", which is really a dismax aggregate
    # of Solr search fields.

    #   config.add_search_field('text') do |field|
    #     # solr_parameters hash are sent to Solr as ordinary url query params.
    #     field.solr_parameters = { :'spellciheck.dictionary' => 'text' }
    #
    #     # :solr_local_parameters will be sent using Solr LocalParams
    #     # syntax, as eg {! qf=$title_qf }. This is neccesary to use
    #     # Solr parameter de-referencing like $title_qf.
    #     # See: http://wiki.apache.org/solr/LocalParams
    #     field.solr_local_parameters = {
    #       qf: '$text_qf',
    #       pf: '$text_pf'
    #     }
    #   end
    #
    #    config.add_search_field('author') do |field|
    #      field.solr_parameters = { :'spellcheck.dictionary' => 'author' }
    #      field.solr_local_parameters = {
    #        qf: '$author_qf',
    #        pf: '$author_pf'
    #      }
    #    end
    #
    #    # Specifying a :qt only to show it's possible, and so our internal automated
    #    # tests can test it. In this case it's the same as
    #    # config[:default_solr_parameters][:qt], so isn't actually neccesary.
    #    config.add_search_field('subject') do |field|
    #      field.solr_parameters = { :'spellcheck.dictionary' => 'subject' }
    #      field.qt = 'search'
    #      field.solr_local_parameters = {
    #        qf: '$subject_qf',
    #        pf: '$subject_pf'
    #   }
    # end

    # If there are more than this many search results, no spelling ("did you
    # mean") suggestion is offered.
    config.spell_max = 5

    # Configuration for autocomplete suggestor
    config.autocomplete_enabled = true
    config.autocomplete_path = 'suggest'

    # FACET FIELDS
    config.add_facet_field 'deadflag_s', label: 'Dead plant?', limit: true
    config.add_facet_field 'gardenlocation_s', label: 'Garden Location', limit: true
    config.add_facet_field 'canonicalName_s', label: 'Scientific Name', limit: true
    config.add_facet_field 'family_s', label: 'Family', limit: true
    config.add_facet_field 'collector_s', label: 'Collector', limit: true
    config.add_facet_field 'locality_s', label: 'Locality', limit: true
    config.add_facet_field 'collcounty_ss', label: 'County', limit: true
    config.add_facet_field 'collstate_ss', label: 'State', limit: true
    config.add_facet_field 'collcountry_ss', label: 'Country', limit: true
    config.add_facet_field 'rare_s', label: 'Rare?', limit: true
    config.add_facet_field 'vouchers_txt', label: 'Has Herbarium Vouchers?', limit: true
    # config.add_facet_field("deaddate_s") do |field|
    #   field.include_in_advanced_search = false
    #   field.label = 'Date dead'
    #   field.range = true
    #   field.index_range = true
    # end
    # config.add_facet_field("collectiondate_s") do |field|
    #   # field[:4]
    #   field.include_in_advanced_search = false
    #   field.label = 'Date collected'
    #   field.range = true
    #   field.index_range = true
    # end
    # config.add_facet_field 'measurement_s', label: 'Dimensions', limit: true
    # config.add_facet_field 'status_s', label: 'Status', limit: true
    config.add_facet_field 'Has image', query: {
      has_image: { label: 'Yes', fq: 'blob_ss:[* TO *]' },
      no_image: { label: 'No', fq: '-(blob_ss:[* TO *])' }
    }

    # SEARCH FIELDS
    [
      ['canonicalName_txt','Scientific Name'],
      ['commonname_txt','Common Name'],
      ['family_txt','Family'],
      ['order_txt','Order'],
      ['division_txt','Division'],
      ['determination_txt','Determination'],
      ['accessionnumber_txt','Accession Number'],
      ['gardenlocation_txt','Garden Location'],
      #  ][['deadflag_txt','Dead?'],
      ['provenancetype_txt','Provenance Type'],
      ['collcountry_txts','Country'],
      ['collstate_txts','State'],
      ['collcounty_txts','County'],
      ['locality_txt','Place Name'],
      ['collector_txt','Collector'],
      ['collectornumber_txt','Collector Number'],
      ['collectiondate_txt','Collection Date'],
      ['rare_txt','Rare?'],
      ['conserveorg_txt','Conservation Organization'],
      ['conservecat_txt','Conservation Category'],
      ['vouchers_txt','Has Herbarium Vouchers?'],
      ['flowercolor_txt','Flower Color'],
      ['habit_txt','Habit'],
      ].each do |search_field|
        config.add_search_field(search_field[0]) do |field|
          field.label = search_field[1]
          #field.solr_parameters = { :'spellcheck.dictionary' => search_field[0] }
          field.solr_parameters = {
            qf: search_field[0],
            pf: search_field[0]
          }
        end
      end

    # 'SHOW' VIEW FIELDS 
    config.add_show_field 'accessionnumber_s', label: 'Accession Number'
    config.add_show_field 'determination_s', label: 'Determination'
    config.add_show_field 'commonname_s', label: 'Common Name'
    config.add_show_field 'family_s', label: 'Family'
    config.add_show_field 'gardenlocation_s', label: 'Garden Location'
    config.add_show_field 'deadflag_s', label: 'Dead?'
    config.add_show_field 'provenancetype_s', label: 'Provenance Type'
    config.add_show_field 'materialtype_s', label: 'Material Received As'
    config.add_show_field 'sex_s', label: 'Sex'
    config.add_show_field 'locality_s', label: 'Place Name'
    config.add_show_field 'collector_s', label: 'Collector'
    config.add_show_field 'collectornumber_s', label: 'Collector Number'
    config.add_show_field 'collectiondate_s', label: 'Collection Date'
    config.add_show_field 'rare_s', label: 'Rare?'
    config.add_show_field 'conservecat_ss', label: 'Conservation Category'
    config.add_show_field 'vouchers_s', label: 'Has Herbarium Vouchers?'
    config.add_show_field 'voucherlist_s', label: 'Voucher Institution'
    config.add_show_field 'floweringverbatim_ss', helper_method: 'render_flower_n_fruit_calendar', label: 'Flowering Months'
    config.add_show_field 'fruitingverbatim_ss', helper_method: 'render_flower_n_fruit_calendar', label: 'Fruiting Months'
    config.add_show_field 'latitude_f', helper_method: 'render_map', label: 'map'
    # config.add_show_field 'blob_ss', helper_method: 'render_media', label: 'Images'
    # gallery

    # 'INDEX' VIEW FIELDS
    config.add_index_field 'accessionnumber_s', label: 'Accession Number'
    # config.add_index_field 'determination_s', label: 'Determination'
    config.add_index_field 'canonicalName_s', label: 'Scientific Name'
    config.add_index_field 'gardenlocation_s', label: 'Garden Location'
    config.add_index_field 'family_s', label: 'Family'
    config.add_index_field 'vouchers_s', label: 'Has Herbarium Vouchers?'
    config.add_index_field 'collector_s', label: 'Collector'
    config.add_index_field 'collectornumber_s', label: 'Collector Number'
    config.add_index_field 'flowercolor_s', label: 'Flower Color'
    # config.add_index_field 'commonname_s', label: 'Common Name'
    # config.add_index_field 'provenancetype_s', label: 'Provenance Type'
    # config.add_index_field 'locality_s', label: 'Place Name'
    # config.add_index_field 'rare_s', label: 'Rare?'
    # config.add_index_field 'deaddate_s', label: 'Dead Date'
    # config.add_index_field 'floweringverbatim_ss', helper_method: 'render_flower_n_fruit_calendar', label: 'Flowering Months'
    # config.add_index_field 'fruitingverbatim_ss', helper_method: 'render_flower_n_fruit_calendar', label: 'Fruiting Months'
    # config.add_index_field 'canonicalNameComplete_s', label: 'canonicalNameComplete_s'
    # config.add_index_field 'blob_ss', helper_method: 'render_media', label: 'Images'

    # sort
    config.index.title_field = 'canonicalName_s'
    config.add_sort_field 'accessionnumber_s asc', label: 'Accession Number A-Z'
    config.add_sort_field 'accessionnumber_s desc', label: 'Accession Number Z-A'
    config.add_sort_field 'determination_s asc', label: 'Determination A-Z'
    config.add_sort_field 'determination_s desc', label: 'Determination Z-A'
    config.add_sort_field 'family_s asc', label: 'Family A-Z'
    config.add_sort_field 'family_s desc', label: 'Family Z-A'
    config.add_sort_field 'gardenlocation_s asc', label: 'Garden Location A-Z'
    config.add_sort_field 'gardenlocation_s desc', label: 'Garden Location Z-A'
  end

  def decode_ark
    # decode ARK ID, e.g. hm21114461@2E1 -> 11-4461.1, hm210k3711a@2Df -> K-3711a-f
    museum_number = CGI.unescape(params[:ark].gsub('@', '%')).sub('hm2', '')
    museum_number = if museum_number[0] == 'x'
      museum_number[1..-1]
    else
      left, right = museum_number[1..2], museum_number[3..-1]
      left = left.gsub(/^0+/, '')
      right = right.gsub(/^0+/, '')
      left + '-' + right
    end

    redirect_to :controller => 'catalog', action: 'index', search_field: 'objmusno_s_lower', q: '"' + museum_number + '"'
    #redirect_to  :controller => 'catalog', action: 'show', id: csid

  end
end
