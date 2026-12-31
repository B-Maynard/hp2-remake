// Bake seamless data textures. RGB stores value, height and weathering masks.
// Node 22+, no dependencies or input images.
import { crc32, deflateSync } from 'node:zlib'
import { writeFileSync } from 'node:fs'
const { floor, sin, abs, min, max, hypot, PI } = Math
const size = 512
const mod = (x, n) => ((x % n) + n) % n
const fract = (x) => x - floor(x)
const smooth = (x) => x * x * (3 - 2 * x)
const clamp = (x) => max(0, min(x, 1))
const mix = (a, b, t) => a + (b - a) * t
function hash(x, y) {
  let a = Math.imul(x, 374761393) + Math.imul(y, 668265263)
  a = Math.imul(a ^ (a >>> 13), 1274126177)
  return ((a ^ (a >>> 16)) >>> 0) / 4294967296
}
function noise(u, v, w, h = w) {
  const x = u * w,
    y = v * h,
    i = floor(x),
    j = floor(y),
    t = smooth(fract(x))
  const row = (k) => mix(hash(mod(i, w), mod(k, h)), hash(mod(i + 1, w), mod(k, h)), t)
  return mix(row(j), row(j + 1), smooth(fract(y)))
}
function sample(kind, u, v) {
  const a = noise(u, v, 5),
    b = noise(u, v, 19),
    c = noise(u, v, 49)
  const fleck = noise(u, v, 151) - 0.5,
    grit = noise(u, v, 512) - 0.5
  const cloud = 0.53 * a + 0.29 * b + 0.18 * c
  const wear = clamp(cloud + 0.28 * fleck + 0.17 * grit)
  const ripple = 0.34 * (b - 0.5) + 0.21 * (c - 0.5) + 0.24 * fleck + 0.19 * grit
  if (kind === 'turf') {
    const leaf = noise(u + 0.009 * b, v, 197, 52)
    const fibre = noise(u, v + 0.012 * c, 65, 248)
    const h = wear + 0.53 * (leaf + fibre - 1)
    return [0.42 + 0.45 * ripple + 0.55 * (h - 0.5), h, cloud]
  }
  if (kind === 'oak' || kind === 'bark') {
    const bark = kind === 'bark'
    const t = u + 0.047 * noise(u, v, 6, 3) + 0.017 * b + 0.004 * c
    const fibres = noise(t, v, 168, 9)
    const ridge = noise(t, v, 31, 4)
    const groove = abs(ridge - 0.5)
    const line = bark ? smooth(clamp(groove * 6)) : sin(t * PI * 106) * 0.24 + 0.5
    const h = 0.28 * fibres + 0.49 * line + 0.23 * wear
    return [0.46 + 0.62 * (h - 0.5) + 0.43 * ripple, h, wear]
  }
  if (kind === 'grain') return [0.49 + ripple, 0.54 + ripple, wear]
  const [nx, ny, warp] = {
    wall: [4, 8, 0.012],
    slate: [4, 4, 0.008],
    brick: [6, 12, 0.004],
    tile: [8, 6, 0.002],
  }[kind]
  const y = (v + warp * ripple) * ny
  const x = (u + warp * (wear - 0.5)) * nx + (floor(y) % 2) * 0.5
  const col = hash(mod(floor(x), nx), mod(floor(y), ny))
  const dx = (0.5 - abs(fract(x) - 0.5)) / nx,
    dy = (0.5 - abs(fract(y) - 0.5)) / ny
  const d = min(dx, dy, (dx + dy) * 0.65) + fleck * 0.002
  const edge = smooth(clamp((d - 0.002) * 93))
  const value = 0.37 + 0.21 * col + 0.35 * ripple + 0.14 * (cloud - 0.5)
  const lip = kind === 'tile' ? 0.16 * fract(y) : 0
  return [
    mix(0.21 + 0.21 * ripple, value, edge) + lip,
    0.17 + 0.46 * edge + 0.14 * col + 0.24 * ripple + lip,
    wear,
  ]
}
function uint(n) {
  const b = Buffer.alloc(4)
  b.writeUInt32BE(n)
  return b
}
function chunk(key, bytes) {
  const data = Buffer.concat([Buffer.from(key), bytes])
  return Buffer.concat([uint(bytes.length), data, uint(crc32(data))])
}
for (const kind of ['wall', 'slate', 'brick', 'tile', 'grain', 'turf', 'oak', 'bark']) {
  const scan = Buffer.alloc(size * (size * 3 + 1))
  let offset = 0
  for (let y = 0; y < size; y++) {
    offset++
    for (let x = 0; x < size; x++)
      for (const f of sample(kind, x / size, y / size)) scan[offset++] = Math.round(255 * clamp(f))
  }
  writeFileSync(
    new URL('../../game/presentation/storm/' + kind + '.png', import.meta.url),
    Buffer.concat([
      Buffer.from('89504e470d0a1a0a', 'hex'),
      chunk('IHDR', Buffer.concat([uint(size), uint(size), Buffer.from([8, 2, 0, 0, 0])])),
      chunk('IDAT', deflateSync(scan)),
      chunk('IEND', Buffer.alloc(0)),
    ]),
  )
}
