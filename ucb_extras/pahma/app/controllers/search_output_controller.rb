class SearchOutputController < ApplicationController
	include SearchDownloads

	# Berkeley Mapper's server asks for these two, without a search in the usual form
	skip_before_action :require_search_params, only: [ :berkeley_mapper_records, :berkeley_mapper_settings ]
	before_action :require_berkeley_mapper, only: [ :berkeley_mapper_records, :berkeley_mapper_settings ]

	def make_map
		search = MapSearch.new(@search_params)
		return open_berkeley_mapper if MapProvider.berkeley_mapper? && search.any?

		@mappable = MapProvider.berkeley_mapper? ? [] : search.items

		respond_to do |format|
		    format.html
		end
	end

	# The records to map, for the search signed into the link
	def berkeley_mapper_records
		search_params = BerkeleyMapper.verify(params[:search])
		return head :not_found if search_params.nil?

		response.headers["Cache-Control"] = "no-store"
		render plain: BerkeleyMapper.records_file(MapSearch.new(search_params).items), content_type: "text/tab-separated-values"
	end

	# How Berkeley Mapper shows them. The same for every search.
	def berkeley_mapper_settings
		render formats: :xml
	end

	private

	def open_berkeley_mapper
		response.headers["Cache-Control"] = "no-store"
		redirect_to BerkeleyMapper.map_url(
			records_url: berkeley_mapper_records_url(search: BerkeleyMapper.sign(@search_params)),
			settings_url: berkeley_mapper_settings_url
		), allow_other_host: true
	end

	def require_berkeley_mapper
		head :not_found unless MapProvider.berkeley_mapper?
	end
end
