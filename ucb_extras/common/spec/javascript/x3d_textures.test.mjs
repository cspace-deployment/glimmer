// Tests for app/javascript/x3d_textures.js (HMP-529). Run with Node 22 or later, from the
// glimmer directory:  node --test ucb_extras/common/spec/javascript/
import { test } from 'node:test'
import assert from 'node:assert/strict'
import {
  legacyAddresses,
  rewriteTextureAddresses,
  isTextureServed,
  fetchRewrittenModel,
  loadX3dModels,
  releasePendingModels
} from '../../app/javascript/x3d_textures.js'

const LEGACY = 'https://webapps.cspace.berkeley.edu/pahma/imageserver'
const SERENA = 'https://mediaserver.cspace.berkeley.edu/pahma/imageserver'
const MODEL_URL = `${SERENA}/blobs/85ca2a7c-30f2-4945-b080/content`

const x3d = (body) => `<?xml version="1.0" encoding="UTF-8"?>
<X3D version="3.0"><head><meta name="filename" content="16-11061.x3d" /></head>
<Scene><Shape><Appearance>${body}</Appearance></Shape></Scene></X3D>`

const texture = (base, csid) => `<ImageTexture url='${base}/blobs/${csid}/content' />`

function modelResponse(text, { status = 200, type = 'model/x3d+xml' } = {}) {
  return new Response(text, { status, headers: { 'content-type': type } })
}

const flush = () => new Promise((resolve) => setTimeout(resolve, 0))

// The image server's answer to HEAD for a texture: a JPEG, or the "unavailable" SVG.
const served = () => new Response(null, { status: 200, headers: { 'content-type': 'image/jpeg' } })
const unavailableImage = () => new Response(null, { status: 200, headers: { 'content-type': 'image/svg+xml' } })

// A fetch that answers GET with `model(url)` and HEAD with `texture(url)` (served by default).
function server(model, texture = served) {
  const requests = []
  const fetchImpl = async (url, options = {}) => {
    const method = options.method || 'GET'
    requests.push(`${method} ${url}`)
    return method === 'HEAD' ? texture(url) : model(url)
  }
  return { fetchImpl, requests }
}

// A stand-in for an <inline> element: records the url it is given.
function fakeInline(dataset, attributes = {}) {
  return {
    dataset,
    attributes: { ...attributes },
    isConnected: true,
    onload: null,
    onerror: null,
    urls: [],
    setAttribute(name, value) { this.attributes[name] = value; if (name === 'url') this.urls.push(value) },
    removeAttribute(name) { delete this.attributes[name] }
  }
}

function fakeRoot(inlines) {
  return {
    querySelectorAll(selector) {
      assert.equal(selector, 'inline[data-x3d-url]')
      return inlines
    }
  }
}

function inlineFor(url = MODEL_URL, attributes = {}) {
  return fakeInline({ x3dUrl: url, textureFrom: LEGACY, textureTo: SERENA }, attributes)
}

function objectUrls() {
  const created = new Map()
  const revoked = []
  let n = 0
  return {
    created,
    revoked,
    createObjectURL: (blob) => { const url = `blob:https://portal.test/${++n}`; created.set(url, blob); return url },
    revokeObjectURL: (url) => revoked.push(url)
  }
}

test('finds each distinct legacy texture address once', () => {
  const text = x3d(texture(LEGACY, 'a') + texture(LEGACY, 'b') + texture(LEGACY, 'a') +
    `<ImageTexture url='"${LEGACY}/blobs/c/content" "https://example.org/d.jpg"' />` + texture(SERENA, 'e'))
  assert.deepEqual(legacyAddresses(text, LEGACY), [
    `${LEGACY}/blobs/a/content`, `${LEGACY}/blobs/b/content`, `${LEGACY}/blobs/c/content`
  ])
  assert.deepEqual(legacyAddresses(x3d(''), LEGACY), [])
})

test('rewrites every legacy texture address and nothing else', () => {
  const text = x3d(texture(LEGACY, 'faf76a71') + texture(LEGACY, 'abc123') +
    `<meta content="${LEGACY}" /><ImageTexture url='https://example.org/other.jpg' />`)
  const result = rewriteTextureAddresses(text, LEGACY, SERENA)

  assert.equal(result, text
    .replace(`${LEGACY}/blobs/faf76a71`, `${SERENA}/blobs/faf76a71`)
    .replace(`${LEGACY}/blobs/abc123`, `${SERENA}/blobs/abc123`))
  // The address without a following "/" isn't a texture address: left as it is.
  assert.ok(result.includes(`content="${LEGACY}"`))
})

test('rewrites only the addresses it is given', () => {
  const text = x3d(texture(LEGACY, 'a') + texture(LEGACY, 'b'))
  const result = rewriteTextureAddresses(text, LEGACY, SERENA, new Set([`${LEGACY}/blobs/b/content`]))
  assert.equal(result, x3d(texture(LEGACY, 'a') + texture(SERENA, 'b')))
  assert.equal(rewriteTextureAddresses(text, LEGACY, SERENA, new Set()), text)
})

test('does not replace an address that only starts like the legacy one', () => {
  const text = x3d(`<ImageTexture url='${LEGACY}2/blobs/x/content' />`)
  assert.equal(rewriteTextureAddresses(text, LEGACY, SERENA), text)
  assert.deepEqual(legacyAddresses(text, LEGACY), [])
})

test('returns the same string when there is nothing to replace', () => {
  const text = x3d(texture(SERENA, 'faf76a71'))
  assert.equal(rewriteTextureAddresses(text, LEGACY, SERENA), text)
  assert.equal(rewriteTextureAddresses(text, LEGACY, LEGACY), text)
  assert.equal(rewriteTextureAddresses(text, '', SERENA), text)
})

test('treats "$" in the new address literally', () => {
  const text = x3d(texture(LEGACY, 'a'))
  assert.ok(rewriteTextureAddresses(text, LEGACY, 'https://x.test/$&').includes("url='https://x.test/$&/blobs/a/content'"))
})

test('isTextureServed accepts a JPEG or PNG, and refuses the "unavailable" SVG, an error or a failed request', async () => {
  const answer = (status, type) => async (url, options) => {
    assert.equal(options.method, 'HEAD')
    return new Response(null, { status, headers: { 'content-type': type } })
  }
  assert.equal(await isTextureServed('u', answer(200, 'image/jpeg')), true)
  assert.equal(await isTextureServed('u', answer(200, 'image/png')), true)
  assert.equal(await isTextureServed('u', answer(200, 'image/svg+xml')), false)
  assert.equal(await isTextureServed('u', answer(404, 'image/jpeg')), false)
  assert.equal(await isTextureServed('u', answer(200, 'text/html')), false)
  assert.equal(await isTextureServed('u', async () => { throw new TypeError('Failed to fetch') }), false)
})

test('fetchRewrittenModel gives a model with rewritten textures as an X3D Blob', async () => {
  const { fetchImpl, requests } = server(async () => modelResponse(x3d(texture(LEGACY, 'faf76a71'))))
  const blob = await fetchRewrittenModel(MODEL_URL, LEGACY, SERENA, fetchImpl)
  assert.equal(blob.type, 'model/x3d+xml')
  assert.equal(await blob.text(), x3d(texture(SERENA, 'faf76a71')))
  assert.deepEqual(requests, [`GET ${MODEL_URL}`, `HEAD ${SERENA}/blobs/faf76a71/content`])
})

test('fetchRewrittenModel keeps the legacy address of a texture the image server won\'t serve', async () => {
  const { fetchImpl } = server(
    async () => modelResponse(x3d(texture(LEGACY, 'served') + texture(LEGACY, 'withheld'))),
    (url) => url.includes('withheld') ? unavailableImage() : served())
  const blob = await fetchRewrittenModel(MODEL_URL, LEGACY, SERENA, fetchImpl)
  assert.equal(await blob.text(), x3d(texture(SERENA, 'served') + texture(LEGACY, 'withheld')))
})

test('fetchRewrittenModel accepts a model served with another type, such as application/xml', async () => {
  const { fetchImpl } = server(async () => modelResponse(x3d(''), { type: 'application/xml' }))
  const blob = await fetchRewrittenModel(MODEL_URL, LEGACY, SERENA, fetchImpl)
  assert.equal(await blob.text(), x3d(''))
})

test('fetchRewrittenModel refuses the "unavailable" image, an error and a page without a scene', async () => {
  const unavailable = async () => modelResponse('<svg xmlns="http://www.w3.org/2000/svg"></svg>', { type: 'image/svg+xml' })
  const notFound = async () => modelResponse('not found', { status: 404, type: 'text/plain' })
  const html = async () => modelResponse('<html><body>Sign in</body></html>', { type: 'text/html' })
  const noScene = async () => modelResponse('<X3D></X3D>', { type: 'application/octet-stream' })

  for (const fetchImpl of [unavailable, notFound, html, noScene]) {
    assert.equal(await fetchRewrittenModel(MODEL_URL, LEGACY, SERENA, fetchImpl), null)
  }
})

test('loadX3dModels gives each model its own rewritten blob: URL, and releases it once loaded', async () => {
  const urls = objectUrls()
  const first = inlineFor(`${SERENA}/blobs/one/content`)
  const second = inlineFor(`${SERENA}/blobs/two/content`)
  const { fetchImpl, requests } = server(async (url) => modelResponse(x3d(texture(LEGACY, url.split('/').at(-2)))))

  loadX3dModels(fakeRoot([first, second]), { fetchImpl, ...urls })
  await flush()

  assert.deepEqual(requests.filter((r) => r.startsWith('GET')), [`GET ${SERENA}/blobs/one/content`, `GET ${SERENA}/blobs/two/content`])
  assert.deepEqual(first.urls, ['blob:https://portal.test/1'])
  assert.deepEqual(second.urls, ['blob:https://portal.test/2'])
  assert.equal(await urls.created.get('blob:https://portal.test/2').text(), x3d(texture(SERENA, 'two')))

  first.onload({ type: 'load' })   // as X3DOM does when the Inline has loaded
  second.onerror({ type: 'error' })
  assert.deepEqual(urls.revoked, ['blob:https://portal.test/1', 'blob:https://portal.test/2'])
  assert.equal(first.onload, null)
})

test('loadX3dModels falls back to the original address when the fetch fails or isn\'t a model', async () => {
  const urls = objectUrls()
  const failing = inlineFor(`${SERENA}/blobs/fails/content`)
  const unavailable = inlineFor(`${SERENA}/blobs/unavailable/content`)
  const fetchImpl = async (url) => {
    if (url.includes('fails')) throw new TypeError('Failed to fetch')
    return modelResponse('<svg/>', { type: 'image/svg+xml' })
  }

  loadX3dModels(fakeRoot([failing, unavailable]), { fetchImpl, ...urls })
  await flush()

  assert.deepEqual(failing.urls, [`${SERENA}/blobs/fails/content`])
  assert.deepEqual(unavailable.urls, [`${SERENA}/blobs/unavailable/content`])
  assert.equal(urls.created.size, 0)
})

test('loadX3dModels loads a model only once, however often it runs on the page', async () => {
  const urls = objectUrls()
  const inline = inlineFor()
  let fetches = 0
  const fetchImpl = async () => { fetches++; return modelResponse(x3d('')) }

  loadX3dModels(fakeRoot([inline]), { fetchImpl, ...urls })
  loadX3dModels(fakeRoot([inline]), { fetchImpl, ...urls })
  await flush()

  assert.equal(fetches, 1)
  assert.equal(inline.urls.length, 1)
  inline.onload()
})

test('loadX3dModels drops a stale blob: URL from a page restored from Turbo\'s cache', async () => {
  const urls = objectUrls()
  const restored = inlineFor(MODEL_URL, { url: 'blob:https://portal.test/revoked' })
  let resolveFetch
  const fetchImpl = () => new Promise((resolve) => { resolveFetch = resolve })

  loadX3dModels(fakeRoot([restored]), { fetchImpl, ...urls })
  assert.equal(restored.attributes.url, undefined)   // removed before X3DOM starts

  resolveFetch(modelResponse(x3d('')))
  await flush()
  assert.deepEqual(restored.urls, ['blob:https://portal.test/1'])
  restored.onload()
})

test('loadX3dModels does nothing for a model whose page was left during the fetch', async () => {
  const urls = objectUrls()
  const inline = inlineFor()
  let resolveFetch
  const fetchImpl = () => new Promise((resolve) => { resolveFetch = resolve })

  loadX3dModels(fakeRoot([inline]), { fetchImpl, ...urls })
  inline.isConnected = false
  resolveFetch(modelResponse(x3d('')))
  await flush()

  assert.deepEqual(inline.urls, [])
  assert.equal(urls.created.size, 0)
})

test('releasePendingModels revokes blob: URLs the viewer hasn\'t loaded, once', async () => {
  const urls = objectUrls()
  const inline = inlineFor()

  loadX3dModels(fakeRoot([inline]), { fetchImpl: async () => modelResponse(x3d('')), ...urls })
  await flush()
  releasePendingModels()
  releasePendingModels()
  inline.onload?.()

  assert.deepEqual(urls.revoked, ['blob:https://portal.test/1'])
})

test('loadX3dModels does nothing on a page without models', () => {
  assert.doesNotThrow(() => loadX3dModels(fakeRoot([]), { fetchImpl: () => assert.fail('no fetch') }))
})
