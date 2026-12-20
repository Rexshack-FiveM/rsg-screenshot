// rsg-screenshot capture page. Draws the game view into a WebGL texture (CfxTexture), reads the pixels back and encodes them.
// Built into html/capture.js together with @citizenfx/three (MIT) by build/build.sh. Not copied from screenshot-basic.
import { OrthographicCamera, Scene, WebGLRenderTarget, LinearFilter, NearestFilter, RGBAFormat, UnsignedByteType, CfxTexture, ShaderMaterial, PlaneBufferGeometry, Mesh, WebGLRenderer } from '@citizenfx/three'

const MIME = { jpg: 'image/jpeg', png: 'image/png', webp: 'image/webp' }
let renderer, target, scene, camera, material, pending = []

function build() {
  const w = window.innerWidth, h = window.innerHeight
  camera = new OrthographicCamera(w / -2, w / 2, h / 2, h / -2, -10000, 10000)
  camera.position.z = 100
  scene = new Scene()
  const quad = new Mesh(new PlaneBufferGeometry(w, h), material)
  quad.position.z = -100
  scene.add(quad)
  target = new WebGLRenderTarget(w, h, { minFilter: LinearFilter, magFilter: NearestFilter, format: RGBAFormat, type: UnsignedByteType })
  renderer.setSize(w, h)
}

function init() {
  const gameTexture = new CfxTexture()
  gameTexture.needsUpdate = true
  material = new ShaderMaterial({
    uniforms: { tDiffuse: { value: gameTexture } },
    vertexShader: 'varying vec2 vUv; void main() { vUv = vec2(uv.x, 1.0 - uv.y); gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }',
    fragmentShader: 'varying vec2 vUv; uniform sampler2D tDiffuse; void main() { gl_FragColor = texture2D(tDiffuse, vUv); }',
  })
  renderer = new WebGLRenderer()
  renderer.setPixelRatio(window.devicePixelRatio)
  renderer.autoClear = false
  const app = document.getElementById('app')
  app.appendChild(renderer.domElement)
  app.style.display = 'none'
  build()
  window.addEventListener('resize', build)
  window.addEventListener('message', ({ data }) => { if (data && data.request) pending.push(data.request) })
  requestAnimationFrame(frame)
}

function frame() {
  requestAnimationFrame(frame)
  renderer.clear()
  renderer.render(scene, camera, target, true)
  while (pending.length) handle(pending.shift())
}

function answer(id, data, err) {
  fetch(`https://${GetParentResourceName()}/result`, { method: 'POST', body: JSON.stringify({ id, data: data || null, err: err || null }) }).catch(() => {})
}

function handle(req) {
  try {
    const w = window.innerWidth, h = window.innerHeight
    const px = new Uint8Array(w * h * 4)
    renderer.readRenderTargetPixels(target, 0, 0, w, h, px)
    const full = document.createElement('canvas')
    full.width = w
    full.height = h
    full.getContext('2d').putImageData(new ImageData(new Uint8ClampedArray(px.buffer), w, h), 0, 0)
    // Scale down, keeping the shape, when a maximum size is asked for.
    let out = full
    const mw = Number(req.maxWidth) || 0, mh = Number(req.maxHeight) || 0
    const k = Math.min(mw > 0 ? mw / w : 1, mh > 0 ? mh / h : 1, 1)
    if (k < 1) {
      out = document.createElement('canvas')
      out.width = Math.max(1, Math.round(w * k))
      out.height = Math.max(1, Math.round(h * k))
      const c = out.getContext('2d')
      c.imageSmoothingQuality = 'high'
      c.drawImage(full, 0, 0, out.width, out.height)
    }
    const type = MIME[req.encoding] || MIME.jpg
    const quality = Math.min(1, Math.max(0.1, Number(req.quality) || 0.85))
    answer(req.id, out.toDataURL(type, quality))
  } catch (e) {
    answer(req.id, null, String((e && e.message) || e))
  }
}

init()
