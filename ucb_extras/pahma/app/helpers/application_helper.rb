# frozen_string_literal: true

module ApplicationHelper

  def get_random_documents(query: '*', limit: 12, sort: 'random')
    params = {
      :q => query,
      :rows => limit,
      :sort => sort
    }
    builder = Blacklight::SearchService.new(config: blacklight_config, user_params: params)
    response = builder.search_results
    # puts response.inspect
    response[:response][:docs].collect { |x| x.slice(:objcsid_s,:canonicalNameComplete_s,:commonname_s,:locality_s, :blob_ss, :gardenlocation_s)}
  end

  def generate_image_gallery
    documents = get_random_documents(query: 'blob_ss:[* TO *]')
    return format_image_gallery_results(documents)
  end

  def search_result_unique_label document, counter, total = nil
    label = Array(document[:objname_s] || 'untitled object').first
    if counter && counter.to_i > 0
      if total && total.to_i > 0
        label += ". #{number_with_delimiter counter} of #{number_with_delimiter total} #{'search result'.pluralize(total)}"
      else
        label += ". Search result #{number_with_delimiter counter}"
      end
    end
    label.html_safe
  end

  def render_csid csid, derivative
    "#{Rails.configuration.x.imageserver_url}/blobs/#{csid}/derivatives/#{derivative}/content"
  end

  def render_status options = {}
    options[:value].collect do |status|
      content_tag(:span, status, class: 'text-danger')
    end.join(', ').html_safe
  end

  def render_alt_text(blob_csid, options, is_external_link=false)
    document = options[:document]
    unless options[:field] == 'card_ss'
      prefix = 'Hearst Museum object'
      total_pages = document[:blob_ss] ? document[:blob_ss].length : 1
      if total_pages > 1
        page_number = document[:blob_ss].find_index(blob_csid)
        if page_number.is_a? Integer
          prefix += " #{page_number + 1} of #{total_pages}"
        end
      end
    else
      prefix = 'Documentation'
      total_pages = document[:card_ss] ? document[:card_ss].length : 1
      if total_pages > 1
        page_number = document[:card_ss].find_index(blob_csid)
        if page_number.is_a? Integer
          prefix += " page #{page_number + 1} of #{total_pages}"
        end
      end
      prefix += ' associated with Hearst Museum object'
    end
    brief_description = unless document[:objdescr_txt].nil? then "described as #{document[:objdescr_txt][0]}" else 'no description available.' end
    if document[:restrictions_ss] && document[:restrictions_ss].include?('notpublic') && !document[:restrictions_ss].include?('public')
      brief_description += ' Notice: Image restricted due to its potentially sensitive nature. Contact Museum to request access.'
    end
    object_name = unless document[:objname_txt].nil? then "titled #{document[:objname_txt][0]}" else 'no title available' end
    object_number = unless document[:objmusno_txt].nil? then "museum number #{document[:objmusno_txt][0]}" else 'no object museum number available' end
    link_description = if is_external_link then '(opens in new tab)' else '' end
    "#{prefix} #{object_name}, #{object_number}, #{brief_description} #{link_description}".html_safe
  end

  def render_media(options)
    # return a list of cards or images
    content_tag(:div) do
      options[:value].collect do |blob_csid|
        content_tag(:a,
          content_tag(:img, '',
            src: render_csid(blob_csid, 'Medium'),
            alt: render_alt_text(blob_csid, options, is_external_link=true),
            class: 'thumbclass'
          ),
          href: "#{Rails.configuration.x.imageserver_url}/blobs/#{blob_csid}/derivatives/OriginalJpeg/content",
          # href: "#{Rails.configuration.x.imageserver_url}/blobs/#{blob_csid}/content",
          target: 'original',
          style: 'padding: 4px;',
          class: 'hrefclass d-inline-block')
      end.join.html_safe
    end
  end

  # Audio and video come from CollectionSpace through an authenticating proxy in the
  # portal's own Apache vhost (/cspace-services/blobs), so the path is relative: each
  # portal (production, QA) uses its own proxy and its own CollectionSpace.
  def cspace_blob_proxy_path(csid)
    "/cspace-services/blobs/#{csid}/content"
  end

  # use authenticating proxy and blob csid to serve audio
  def render_audio_csid options = {}
    # render audio player
    content_tag(:div) do
      options[:value].collect do |audio_csid|
        source_url = cspace_blob_proxy_path(audio_csid)
        content_tag(:audio,
          content_tag(:source,
            content_tag(:p,
              [
                "I'm sorry; your browser doesn't support HTML5 audio in MPEG format. ",
                link_to('Download the MPEG', source_url, download: "#{audio_csid}.mpeg"),
                ' to play it on your device.'
              ].join.html_safe
            ),
            src: source_url,
            id: 'audio_csid',
            type: 'audio/mpeg'
          ),
          controls: 'controls'
        )
      end.join.html_safe
    end
  end

  # use authenticating proxy and blob csid to serve video
  def render_video_csid options = {}
    # render video player
    content_tag(:div) do
      options[:value].collect do |video_csid|
        source_url = cspace_blob_proxy_path(video_csid)
        content_tag(:video,
          content_tag(:source,
            content_tag(:p,
              [
                "I'm sorry; your browser doesn't support HTML5 video in MP4 with H.264.",
                 link_to('Download the MP4', source_url, download: "#{video_csid}.mp4"),
                ' to play it on your device.'
              ].join.html_safe
            ),
            src: source_url,
            id: 'video_csid',
            type: 'video/mp4'
          ),
          controls: 'controls'
        )
      end.join.html_safe
    end
  end

  # Attributes of a 3D model's <inline>. A model's texture addresses, inside its X3D file,
  # point to the legacy image server, which the browser can't use from another server
  # (MON-120). When the portal uses another image server, the inline gets no url: the
  # script x3d_textures.js fetches the model, rewrites the addresses of the textures the
  # portal's image server serves, and gives the viewer the result, or the original address
  # if that fails (HMP-529).
  def x3d_inline_attributes(x3d_csid)
    imageserver_url = Rails.configuration.x.imageserver_url
    model_url = "#{imageserver_url}/blobs/#{x3d_csid}/content"
    attributes = { id: 'x3d', type: 'model/x3d+xml' }
    if imageserver_url == Imageserver::DEFAULT_URL
      attributes.merge(url: model_url)
    else
      attributes.merge(data: {
        x3d_url: model_url,
        texture_from: Imageserver::DEFAULT_URL,
        texture_to: imageserver_url
      })
    end
  end

  def render_x3d_csid options = {}
    # render x3d object
    content_tag(:div) do
      options[:value].collect do |x3d_csid|
        content_tag(:x3d,
          content_tag(:scene,
            content_tag(:inline, '', **x3d_inline_attributes(x3d_csid))),
          aria: {label: render_alt_text(x3d_csid, options)},
          role: 'img',
          class: 'x3d-object')
      end.join.html_safe
    end
  end

  # compute ark from museum number and render as a link
  def render_ark options = {}
    # encode museum number as ARK ID, e.g. 11-4461.1 -> hm21114461@2E1, K-3711a-f -> hm210K3711a@2Df
    options[:value].collect do |musno|
      ark = 'hm2' + if musno.include? '-'
        left, right = musno.split('-', 2)
        left = '1' + left.rjust(2, '0')
        right = right.rjust(7, '0')
        CGI.escape(left + right).gsub('%', '@').gsub('.', '@2E').gsub('-', '@2D').downcase
      else
        'x' + CGI.escape(musno).gsub('%', '@').gsub('.', '@2E').downcase
      end
      link_text = 'ark:/21549/' + ark

      link_to(
        link_text,
        'https://n2t.net/' + link_text,
        aria: {
          label: 'permalink: ' + link_text
        }
      )
    end.join.html_safe
  end
end
