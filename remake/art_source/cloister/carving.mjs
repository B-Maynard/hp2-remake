import { part, cut, slab, wire, scroll, post, star, circle, ring, series, sin, cos, PI } from './masonry.mjs'
const sides = [-1, 1]

// Rows of tapered lancet petals. The same compass construction appears on
// both the windows and doors, in different glass and metal finishes.
export function rosette(y, r, z, door = false) {
  cut('Midnight', circle(0, y, r, 48), 70, z)
  ring('Bronze', 0, y, r, 50, z, 31, 48)
  ring('Ormolu', 0, y, r - 14, 10, z + 31, 9, 48)
  ring('Brass', 0, y, r - 61, 17, z, 20, 48)
  for (let i = 0; i < 12; i++) {
    const a = (PI * i) / 6
    const map = ([u, v]) => [r * (v * cos(a) - u * sin(a)), y + r * (v * sin(a) + u * cos(a))]
    const petal = [
      [0, 0.21],
      [-0.096, 0.35],
      [-0.119, 0.56],
      [-0.086, 0.678],
      [0, 0.8],
      [0.086, 0.678],
      [0.119, 0.56],
      [0.096, 0.35],
    ]
    cut('Brass', petal.map(map), z, z + 17)
    cut(
      i % 2 ? (door ? 'Honey' : 'Azure') : 'Mist',
      petal.map(([u, v]) => map([u * 0.82, 0.5 + (v - 0.5) * 0.9])),
      z + 16,
      z + 22,
      4,
    )
    const [x, b] = map([0, 0.946])
    cut('Ormolu', circle(x, b, 12, 8), z + 39, z + 51, 3)
  }
  ring('Ormolu', 0, y, r * 0.29, 14, z + 23, 13)
  star(door ? 'Honey' : 'Light', 0, y, 0.423 * r, z + 37)
  cut('Bronze', circle(0, y, r * 0.13, 16), z + 42, z + 53)
  cut('Light', circle(0, y, r * 0.102, 16), z + 52, z + 69, 9)
}

export function hinges() {
  // Forged bifurcated strap ends, turned rivets and escutcheons.
  for (const s of sides) {
    for (const y of [500, 1950]) {
      for (const t of sides) {
        wire(
          'Iron',
          [
            [977 * s, y, 145, 41],
            [850 * s, y + 34 * t, 146, 32],
            [710 * s, y + 117 * t, 147, 25],
            [632 * s, y + 157 * t, 150, 20],
          ],
          18,
        )
        scroll('Iron', s * 536, y + t * 157, 151, s, t, 96, 20)
        cut('Brass', circle(536 * s, y + 157 * t, 18, 8), 154, 172, 6)
      }
      for (const x of [490, 730, 960]) {
        cut('Bronze', circle(x * s, y, 32, 12), 158, 170)
        cut('Ormolu', circle(x * s, y, 24, 12), 169, 188, 11)
      }
      cut(
        'Brass',
        [
          [226 * s, y],
          [327 * s, y + 64],
          [405 * s, y],
          [327 * s, y - 64],
        ],
        155,
        176,
        8,
      )
      post(
        'Bronze',
        s * 1019,
        166,
        [
          [y - 165, 18],
          [y - 129, 44],
          [y - 83, 32],
          [y + 83, 32],
          [y + 129, 44],
          [y + 165, 18],
        ],
        12,
      )
    }
    const x = 181 * s
    cut(
      'Iron',
      [
        [x, 1443],
        [x + 94, 1302],
        [x + 65, 1210],
        [x, 1024],
        [x - 65, 1210],
        [x - 94, 1302],
      ],
      123,
      146,
      10,
    )
    ring('Ormolu', x, 1280, 66, 13, 146, 16, 24)
    wire(
      'Brass',
      series(25, (i) => [
        x + 88 * cos((i * PI) / 12),
        1190 + 88 * sin((i * PI) / 12),
        207 - 23 * sin((i * PI) / 12),
      ]),
      15,
      8,
    )
    cut('Ormolu', circle(x, 1280, 37, 16), 143, 213, 11)
    slab('Bronze', 542 * s, 102, 992, 117, 121, 150, 9, 21)
    for (let i = 0; i < 7; i++) cut('Brass', circle((119 + 141 * i) * s, 102, 16, 8), 149, 162, 6)
  }
}

export function dais() {
  part('Dais')
  slab('Dusk', 0, 568, 8476, 1134, -2249, 2144, 19)
  for (const [m, y, h, d] of [
    ['Ash', 93, 186, 2245],
    ['Clay', 190, 55, 2230],
    ['Bronze', 233, 44, 2190],
    ['Clay', 965, 84, 2207],
    ['Chalk', 1018, 41, 2227],
    ['Dusk', 1086, 98, 2241],
    ['Clay', 1164, 72, 2250],
  ]) {
    slab(m, 0, y, 8500, h, -2250, d, Math.min(17, h / 4))
  }
  // A blind arcade with recessed trefoils and shafts along the face.
  for (let i = -6; i <= 6; i++) {
    const x = i * 629
    const arch = (r) =>
      series(21, (j) => {
        const a = (PI * j) / 20
        return [x + r * cos(a), 593 + r * sin(a) * (1 + 0.24 * sin(a) ** 8)]
      })
    cut('Slate', [[x - 257, 229], [x + 257, 229], ...arch(257)], 2141, 2159)
    wire(
      'Clay',
      arch(264).map(([a, b]) => [a, b, 2183]),
      39,
    )
    wire(
      'Brass',
      arch(224).map(([a, b]) => [a, b, 2176]),
      10,
      5,
    )
    for (let j = 0; j < 3; j++) {
      const a = (j * PI * 2) / 3
      ring('Bronze', x + 92 * sin(a), 587 + 92 * cos(a), 102, 22, 2160, 32, 16)
    }
    star('Brass', x, 587, 102, 2193)
  }
  for (let i = -7; i < 7; i++) {
    post(
      'Clay',
      (i + 0.5) * 629,
      2175,
      [
        [204, 83],
        [290, 83],
        [322, 46],
        [568, 46],
        [618, 74],
        [651, 74],
      ],
      10,
    )
  }
  part('Mosaic', true)
  // The polished slate inset sits 2–8 mm above the landing.
  slab('Slate', 0, 0, 8160, 4130, -16, 2, 0, 220)
  for (const s of sides) {
    for (const d of [0, 80]) {
      slab('Brass', 0, s * (1900 - d), 7820 - 2 * d, 19, 1, 5)
      slab('Brass', s * (3900 - d), 0, 19, 3780 - 2 * d, 1, 5)
    }
    for (const x of [2190, 3220]) {
      ring('Bronze', s * x, 0, 402, 36, 2, 6)
      star('Ormolu', s * x, 0, 364, 3)
    }
  }
  for (const r of [1594, 1488, 975, 526]) ring('Brass', 0, 0, r, 25, 1, 6, 64)
  for (let i = 0; i < 32; i++) {
    const a = (PI * i) / 16
    if (i % 4 === 0) continue
    const p = (r, b) => [r * cos(a + b), r * sin(a + b)]
    cut('Bronze', [p(1105, 0), p(1290, 0.07), p(1440, 0), p(1290, -0.07)], 2, 8)
  }
  star('Ormolu', 0, 0, 1670, 3)
  star('Marble', 0, 0, 1400, 11)
  star('Brass', 0, 0, 1040, 19)
}

export function textile() {
  // Repeating lozenges with smaller alternating chevrons in the central pile.
  for (let j = -4; j <= 4; j++) {
    const y = j * 2130
    for (const s of sides) {
      cut(
        'Brocade',
        [
          [0, y + 994],
          [s * 1020, y],
          [0, y - 994],
          [0, y - 920],
          [s * 943, y],
          [0, y + 920],
        ],
        32,
        35,
      )
      for (const t of sides) {
        cut(
          'Brocade',
          [
            [s * 1060, y + 406 * t],
            [s * 1060, y + 921 * t],
            [s * 534, y + 921 * t],
          ],
          32,
          35,
        )
        star('Hem', s * 924, y + 775 * t, 109, 35)
      }
    }
    star('Brocade', 0, y, 828, 32)
    star('Velvet', 0, y, 676, 40)
    ring('Brocade', 0, y, 358, 26, 33, 8, 32)
    star('Silk', 0, y, 209, 48)
  }
}
