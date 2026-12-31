// Millimetres. Panel profiles face +Z, paving faces +Y.
export const { sin, cos, PI, sqrt } = Math
export const series = (n, fn) => Array.from({ length: n }, (_, i) => fn(i))
let seed = 3407
export function random() {
  seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
  return seed / 4294967296
}
const parts = {}
let surfaces, transform
export function part(name, flat = false) {
  surfaces = parts[name] = {}
  transform = flat ? ([x, y, z]) => [x, z, -y] : (p) => p
}
function patch(mat, points, faces) {
  const mesh = (surfaces[mat] ??= { vertices: [], faces: [] })
  const base = mesh.vertices.length
  for (const p of points) mesh.vertices.push(transform(p).map((v) => Math.round(v * 100) / 1e5))
  for (const f of faces) mesh.faces.push(f.map((i) => base + i))
}
// Join an ordered stack of contours. Keep normals split at the tooling edges.
export function stack(mat, rows) {
  const n = rows[0].length,
    ids = series(n, (i) => i),
    faces = [[...ids].reverse()]
  for (let r = 1; r < rows.length; r++)
    for (const i of ids) {
      const a = (r - 1) * n + i,
        b = (r - 1) * n + ((i + 1) % n)
      faces.push([a, b, b + n, a + n])
    }
  faces.push(ids.map((i) => i + (rows.length - 1) * n))
  patch(mat, rows.flat(), faces)
}
export function cut(mat, poly, back, front, bevel = 0) {
  let area = 0,
    x = 0,
    y = 0
  for (const [i, [u, v]] of poly.entries()) {
    const [s, t] = poly[(i + 1) % poly.length]
    area += u * t - v * s
    x += u / poly.length
    y += v / poly.length
  }
  if (area < 0) poly = [...poly].reverse()
  const row = (z) => poly.map(([a, b]) => [a, b, z])
  const rows = [row(back), row(front - bevel)]
  if (bevel)
    rows.push(
      poly.map(([a, b]) => [
        a - Math.sign(a - x) * Math.min(Math.abs(a - x) * 0.5, bevel),
        b - Math.sign(b - y) * Math.min(Math.abs(b - y) * 0.5, bevel),
        front,
      ]),
    )
  stack(mat, rows)
}
export function slab(mat, x, y, w, h, back, front, b = 0, c = 0) {
  const a = x - w / 2,
    d = x + w / 2,
    l = y - h / 2,
    u = y + h / 2
  cut(
    mat,
    c
      ? [
          [a + c, l],
          [d - c, l],
          [d, l + c],
          [d, u - c],
          [d - c, u],
          [a + c, u],
          [a, u - c],
          [a, l + c],
        ]
      : [
          [a, l],
          [d, l],
          [d, u],
          [a, u],
        ],
    back,
    front,
    b,
  )
}
export function post(mat, x, z, profile, n = 12) {
  stack(
    mat,
    profile.map(([y, r]) =>
      series(n, (i) => {
        const a = ((i + 0.5) * 2 * PI) / n
        return [x + r * cos(a), y, z - r * sin(a)]
      }),
    ),
  )
}
export const circle = (x, y, r, n = 32) =>
  series(n, (i) => [x + r * cos((i * 2 * PI) / n), y + r * sin((i * 2 * PI) / n)])
export function ring(mat, x, y, r, w, z, d, n = 32) {
  // A continuous annulus avoids hidden coincident faces between sections.
  const rows = [
    [r - w, z],
    [r, z],
    [r, z + d],
    [r - w, z + d],
  ]
  const faces = []
  for (let j = 0; j < 4; j++) {
    const a = j * n,
      b = ((j + 1) % 4) * n
    for (let i = 0; i < n; i++) {
      const k = (i + 1) % n
      faces.push([a + i, a + k, b + k, b + i])
    }
  }
  patch(
    mat,
    rows.flatMap(([radius, depth]) => circle(x, y, radius, n).map(([u, v]) => [u, v, depth])),
    faces,
  )
}
export function star(mat, x, y, r, z, n = 8) {
  cut(
    mat,
    series(n * 2, (i) => {
      const a = (PI * i) / n,
        k = i % 2 ? 0.32 : i % 4 ? 0.7 : 1
      return [x + r * k * cos(a), y + r * k * sin(a)]
    }),
    z,
    z + 7,
  )
}
export function operations(palette) {
  const ops = []
  for (const [ref, [color, roughness = 0.82, metalness = 0, emissive]] of Object.entries(palette))
    ops.push({ op: 'material.create', ref, name: ref, color, roughness, metalness, emissive })
  for (const [name, meshes] of Object.entries(parts)) {
    ops.push({ op: 'group', name, ref: name })
    for (const [key, mesh] of Object.entries(meshes)) {
      if (!palette[key]) throw Error(key)
      ops.push({
        op: 'primitive.mesh',
        name: name + '_' + key,
        ref: name + '_' + key,
        mesh,
        material: '$' + key,
        parent: '$' + name,
      })
      if (
        (name === 'Vault' && ['Slate', 'Clay', 'Chalk', 'Ash'].includes(key)) ||
        key === 'Crystal' ||
        (name === 'Hourglass' && ['Bronze', 'Marble', 'Ormolu'].includes(key))
      )
        ops.push({ op: 'object.set', target: '$' + name + '_' + key, smooth: true })
    }
  }
  return ops
}
// Use a single inward-facing skin. Opposing faces on the same vertices
// would cancel the averaged normals along the arch.
export function vaultStrip(mat, a, b) {
  const n = a.length
  const faces = series(n - 1, (i) => [i, i + 1, n + i + 1, n + i])
  patch(mat, [...a, ...b], faces)
}
export function cloth(mat, quad) {
  patch(mat, quad, [
    [0, 1, 2, 3],
    [3, 2, 1, 0],
  ])
}

// Round wire or moulding swept through a 2D path at varying depth.
// The end tangent controls each cut, so tight volutes keep a round section.
export function wire(mat, path, r, n = 7) {
  const rows = path.map(([x, y, z, width = r], i) => {
    const a = path[Math.max(0, i - 1)],
      b = path[Math.min(i + 1, path.length - 1)]
    const dx = b[0] - a[0],
      dy = b[1] - a[1],
      l = Math.hypot(dx, dy)
    if (!l) throw Error('Wire requires a tangent')
    return series(n, (j) => {
      const t = (2 * PI * j) / n
      return [x - (dy / l) * width * cos(t), y + (dx / l) * width * cos(t), z + width * sin(t)]
    })
  })
  stack(mat, rows)
}
export function scroll(mat, x, y, z, s, t, r, width) {
  wire(
    mat,
    series(22, (i) => {
      const a = (i * PI) / 12,
        k = r * (1 - 0.039 * i)
      return [x + s * k * cos(a), y + t * k * sin(a), z, width * (1 - i * 0.027)]
    }),
    width,
  )
}
