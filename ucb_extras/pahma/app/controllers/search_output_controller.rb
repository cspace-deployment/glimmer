class SearchOutputController < ApplicationController
	include SearchDownloads

	def make_map
		@mappable = MapSearch.new(@search_params).items

		respond_to do |format|
		    format.html
		end
	end
end
