// HMP-529: load PAHMA's 3D models with their textures from the portal's image server.
//
// A model's texture address is written inside its X3D file and points to the legacy
// image server (webapps), whose redirect has no CORS header, so the browser blocks the
// texture and the model is drawn black. When the portal uses another image server,
// render_x3d_csid renders each <inline> without a url, with these data attributes:
//
//   data-x3d-url        the model's address on the portal's image server
//   data-texture-from   the legacy image server address to replace
//   data-texture-to     the portal's image server address
//
// loadX3dModels fetches each model and asks the portal's image server (HEAD) for each
// texture the file names on the legacy server. It replaces the legacy address with the
// portal's only for the textures the image server serves, leaves everything else in the
// file as it is, and gives X3DOM the result as a blob: URL. A texture the image server
// won't serve keeps its legacy address and stays black, as before, rather than being
// painted with the image server's "unavailable" image.
//
// If the fetch fails, or the answer isn't a model (the image server answers a file it
// won't serve with an "unavailable" image and status 200), X3DOM gets the original
// address, as before this change.
//
// Notes on X3DOM 1.7.2 (portal/vendor/javascript/x3dom.js):
// - An Inline's url containing ":" is absolute, so a blob: URL is used as is. Relative
//   addresses inside the file would resolve against the blob: URL, but they resolve to
//   nothing useful against /blobs/<csid>/content either, so nothing is lost.
// - It parses the answer as XML whatever its type (overrideMimeType('text/xml')).
// - Setting the url attribute after X3DOM has started (re)loads the Inline.
// - It calls the element's onload / onerror properties when the Inline loads or fails;
//   listeners added with addEventListener before it starts are never called.

const SCENE_TAG = /<scene[\s>]/i
const pendingReleases = new Set()

function escapeRegExp(text) {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
}

// Texture addresses on the legacy server: "<from>/" up to a quote, space or tag mark.
function legacyAddressPattern(from) {
  return new RegExp(`${escapeRegExp(from)}/[^\\s"'<>]*`, 'g')
}

// The distinct legacy addresses in a file, in order.
export function legacyAddresses(text, from) {
  if (!from || !text.includes(`${from}/`)) return []
  return [...new Set(text.match(legacyAddressPattern(from)))]
}

// Replace "<from>/" with "<to>/" in the legacy addresses (all of them, or those in
// `addresses`). Returns the text unchanged (the same string, no copy) when there is
// nothing to replace.
export function rewriteTextureAddresses(text, from, to, addresses = null) {
  if (!from || !to || from === to || !text.includes(`${from}/`)) return text
  if (addresses && addresses.size === 0) return text

  return text.replace(legacyAddressPattern(from), (address) =>
    (!addresses || addresses.has(address)) ? to + address.slice(from.length) : address)
}

// Does the image server serve this texture? It answers one it won't serve with its
// "unavailable" image, an SVG, and status 200. Textures are JPEG or PNG.
export async function isTextureServed(url, fetchImpl = globalThis.fetch) {
  try {
    const response = await fetchImpl(url, { method: 'HEAD' })
    const type = (response.headers.get('content-type') || '').toLowerCase()
    return response.ok && type.startsWith('image/') && !type.startsWith('image/svg')
  } catch {
    return false
  }
}

// Fetch a model and rewrite the addresses of the textures the image server serves.
// Returns a Blob, or null when the original address should be used instead.
export async function fetchRewrittenModel(url, from, to, fetchImpl = globalThis.fetch) {
  const response = await fetchImpl(url)
  if (!response.ok) return null

  const type = (response.headers.get('content-type') || '').toLowerCase()
  if (type.startsWith('image/') || type.startsWith('text/html')) {
    if (response.body) response.body.cancel().catch(() => {})
    return null
  }

  const text = await response.text()
  if (!SCENE_TAG.test(text)) return null

  let rewritten = text
  if (from && to && from !== to) {
    const addresses = legacyAddresses(text, from)
    const served = await Promise.all(addresses.map((address) =>
      isTextureServed(to + address.slice(from.length), fetchImpl)))
    rewritten = rewriteTextureAddresses(text, from, to,
      new Set(addresses.filter((_, i) => served[i])))
  }

  return new Blob([rewritten], { type: 'model/x3d+xml' })
}

// Revoke the blob: URLs X3DOM hasn't loaded yet (when leaving the page).
export function releasePendingModels() {
  for (const release of [...pendingReleases]) release()
}

function giveUrl(inline, url) {
  if (inline.isConnected) inline.setAttribute('url', url)
}

function loadModel(inline, { fetchImpl, createObjectURL, revokeObjectURL }) {
  const originalUrl = inline.dataset.x3dUrl

  fetchRewrittenModel(originalUrl, inline.dataset.textureFrom, inline.dataset.textureTo, fetchImpl)
    .catch(() => null)
    .then((blob) => {
      // The page may have been left while the model was being fetched.
      if (!inline.isConnected) return
      if (!blob) {
        giveUrl(inline, originalUrl)
        return
      }

      const blobUrl = createObjectURL(blob)
      const release = () => {
        if (!pendingReleases.delete(release)) return
        revokeObjectURL(blobUrl)
        inline.onload = null
        inline.onerror = null
      }
      pendingReleases.add(release)
      inline.onload = release
      inline.onerror = release
      giveUrl(inline, blobUrl)
    })
}

// Start loading every model on the page that waits for one. Call it before x3dom.reload().
// Safe to call more than once on the same page (Blacklight.onLoad runs on every Turbo
// visit and frame load).
export function loadX3dModels(root = document, {
  fetchImpl = globalThis.fetch,
  createObjectURL = (blob) => URL.createObjectURL(blob),
  revokeObjectURL = (url) => URL.revokeObjectURL(url)
} = {}) {
  root.querySelectorAll('inline[data-x3d-url]').forEach((inline) => {
    // A JS property, so it isn't copied into Turbo's cached snapshots of the page.
    if (inline.x3dModelRequested) return
    inline.x3dModelRequested = true

    // A page restored from Turbo's cache may carry a blob: URL that was revoked: drop it
    // before X3DOM starts, so the model isn't loaded twice.
    inline.removeAttribute('url')
    loadModel(inline, { fetchImpl, createObjectURL, revokeObjectURL })
  })
}

if (typeof document !== 'undefined') {
  document.addEventListener('turbo:before-render', releasePendingModels)
}
