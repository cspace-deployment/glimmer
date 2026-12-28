xml.instruct!
xml.berkeleymapper do
  xml.metadata do
    xml.name "Phoebe A. Hearst Museum of Anthropology"
    xml.abstract "Search results that have a location, up to #{number_with_delimiter(MapSearch::MAX_RECORDS)} records."
  end
  xml.recordlinkback do
    # Berkeley Mapper fills in each record's ID
    xml.linkback method: "pattern", linkurl: "#{root_url}catalog/${Record ID}", text: "View record", fieldname: "Record"
  end
  xml.concepts do
    BerkeleyMapper::COLUMNS.each do |column, type|
      xml.concept(
        viewlist: BerkeleyMapper::HIDDEN.include?(column) ? 0 : 1,
        colorlist: BerkeleyMapper::COLOR_BY.include?(column) ? 1 : 0,
        datatype: type,
        alias: column
      )
    end
  end
  color_by = BerkeleyMapper::COLOR_BY.first
  xml.colors method: "dynamicfield", fieldname: BerkeleyMapper::COLUMNS[color_by], label: color_by
end
