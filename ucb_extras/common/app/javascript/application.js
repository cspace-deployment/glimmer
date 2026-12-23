// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
window.process = { env: { NODE_ENV: 'production' } };

import '@hotwired/turbo-rails'
import '@hotwired/stimulus'
import '@hotwired/stimulus-loading'
import 'controllers'
import 'jquery'
import 'bootstrap'
import Rails from '@rails/ujs'
import 'openseadragon'
import Blacklight from 'blacklight'
import 'blacklight-gallery'
import BlacklightRangeLimit from 'blacklight-range-limit'
import {far} from "@fortawesome/free-regular-svg-icons"
import {fas} from "@fortawesome/free-solid-svg-icons"
import {fab} from "@fortawesome/free-brands-svg-icons"
import {library} from "@fortawesome/fontawesome-svg-core"
import "@fortawesome/fontawesome-free"
import FocusManagement from 'focus'
import ModalAccessibility from 'modal'
import SlideshowModalAccessibility from 'slideshow-modal'
import { loadX3dModels } from 'x3d-textures'

Rails.start()

// Initialize blacklight_range_limit
BlacklightRangeLimit.init({onLoadHandler: Blacklight.onLoad})

// x3dom (PAHMA only) changes each <x3d> element as it draws it: it adds a canvas, a state
// viewer and a progress bar, writes default attributes on the scene and the inline (among them
// an empty nameSpaceName, which makes x3dom copy the loaded model into the <inline>), and runs
// a render loop. Turbo's cached copy of the page keeps those changes but not x3dom's state, so
// on a restored page x3dom.reload() would add a second canvas below the empty copied one, and
// another copy of the model. So we keep a copy of each <x3d> as the server sent it, and before
// Turbo caches the page we stop each viewer and put the copy back.
function keepX3dSources() {
  document.querySelectorAll('x3d').forEach(function(x3d) {
    if (!x3d.x3dSource) x3d.x3dSource = x3d.cloneNode(true)
  })
}

document.addEventListener('turbo:before-cache', function() {
  if (!window.x3dom) return

  var x3dCanvases = x3dom.canvases || []
  x3dCanvases.forEach(function(x3dCanvas) {
    try {
      if (x3dCanvas.doc) x3dCanvas.doc.shutdown(x3dCanvas.gl)
    } catch (e) {
      console.warn('x3dom shutdown failed', e)
    }
    // x3dom's render loop stops once the element has no runtime
    if (x3dCanvas.x3dElem) x3dCanvas.x3dElem.runtime = null
  })
  x3dom.canvases = []

  document.querySelectorAll('x3d').forEach(function(x3d) {
    if (x3d.x3dSource) x3d.replaceWith(x3d.x3dSource)
  })
})

Blacklight.onLoad(function() {
  window.Blacklight = Blacklight

  // Initialize blacklight-gallery
  $('.documents-masonry').BlacklightMasonry()
  $('.documents-slideshow').slideshow()

  // x3dom is only available in PAHMA (for rendering 3D objects)
  if (window.x3dom) {
    // Keep the server's copy of each <x3d> first (HMP-531), so it has no url yet; then fetch
    // the models whose texture addresses must be rewritten (HMP-529), then start x3dom
    keepX3dSources()
    loadX3dModels()
    x3dom.reload()
  }

  library.add(far, fas, fab)

  // Initialize our custom JS
  FocusManagement()
  ModalAccessibility()
  SlideshowModalAccessibility()
});
