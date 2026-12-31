import { rosette, hinges, dais, textile } from './carving.mjs'
import { hourglass } from './reliquary.mjs'
import {
  stack as tie,
  wire,
  scroll,
  cloth,
  vaultStrip,
  part,
  random,
  cut,
  slab,
  post,
  circle,
  ring,
  star,
  series,
  operations,
  cos,
  sin,
  PI,
  sqrt,
} from './masonry.mjs'
const palette = {
  Niello: ['#171524', 0.48, 0.1],
  Gilt: ['#f3b953', 0.34, 0.32],
  Ivory: ['#ffeacf', 0.48, 0.08],
  Copper: ['#b46829', 0.42, 0.32],
  Argent: ['#c5dfe7', 0.29, 0.31],
  Steel: ['#586479', 0.43, 0.22],
  Grout: ['#3b3536'],
  Ash: ['#88786c'],
  Dusk: ['#776964'],
  Clay: ['#998678'],
  Chalk: ['#c3ac8b'],
  Slate: ['#424352', 0.55],
  Pewter: ['#686475', 0.55],
  Flint: ['#797681', 0.58],
  Pearl: ['#918992', 0.58],
  Brass: ['#d99a44', 0.35, 0.48],
  Bronze: ['#795335', 0.41, 0.42],
  Iron: ['#282536', 0.42, 0.38],
  Midnight: ['#223454', 0.35, 0, '#142c56'],
  Azure: ['#426796', 0.32, 0, '#346199'],
  Mist: ['#80b8ca', 0.32, 0, '#6aa5c6'],
  Honey: ['#efa747', 0.3, 0, '#ee9125'],
  Light: ['#fff4ac', 0.35, 0, '#ffce69'],
  Silk: ['#bc883e', 0.66],
  Brocade: ['#591732', 0.87],
  Garnet: ['#863957', 0.35, 0, '#7c2537'],
  Oak: ['#673836'],
  Walnut: ['#422937'],
  Velvet: ['#842039'],
  Hem: ['#491831'],
  Ormolu: ['#eab661', 0.27, 0.61],
  Marble: ['#28283c', 0.28],
  Crystal: ['#cbe9f4', 0.11],
  Enamel: ['#47273a', 0.27],
  Jewels: ['#c73e3d', 0.24],
  Heart: ['#742037', 0.26],
  Flash: ['#ffaa86', 0.19],
}
const sides = [-1, 1]
part('Ashlar')
slab('Grout', 0, 3500, 5800, 7000, -80, 0)
for (let j = 0; j < 18; j++) {
  const h = 7000 / 18
  let x = -2900
  for (let i = 0; i < 8; i++) {
    const end = i === 7 ? 2900 : -2900 + (i + 1) * 725 + (j % 2 ? -270 : 0) + random() * 160 - 80
    slab(
      ['Ash', 'Dusk', 'Ash', 'Clay'][Math.floor(random() * 4)],
      (x + end) / 2,
      (j + 0.5) * h,
      end - x - 8,
      h - 9,
      -5,
      40 + random() * 20,
      12 + random() * 7,
      14 + random() ** 3 * 48,
    )
    x = end
  }
}
// Stepped plinth, string courses and overhanging cornice.
for (const [m, y, h, z] of [
  ['Dusk', 0, 185, 190],
  ['Ash', 180, 145, 153],
  ['Chalk', 320, 54, 175],
  ['Dusk', 805, 88, 122],
  ['Clay', 887, 67, 155],
  ['Dusk', 6400, 150, 130],
  ['Chalk', 6545, 74, 175],
  ['Ash', 6614, 227, 205],
  ['Clay', 6830, 170, 290],
])
  slab(m, 0, y + h / 2, 5800, h, 10, z, Math.min(h / 4, 25))
for (let i = -10; i <= 10; i++) slab('Clay', i * 268, 6754, 140, 161, 170, 266, 16)

// Two circular arcs meet at the apex. Each band has its own spring line and depth.
function arch(x, y, w, m, width, z, count = 12, gap = 0) {
  for (const s of sides) {
    const point = (i, d) => {
      const a = (i * Math.acos(w / (2 * w + d))) / count
      return [x + s * ((2 * w + d) * cos(a) - w), y + (2 * w + d) * sin(a) * (y === 3530 ? 0.89 : 1)]
    }
    for (let i = 0; i < count; i++)
      cut(
        m,
        [point(i + gap, 0), point(i + 1 - gap, 0), point(i + 1 - gap, width), point(i + gap, width)],
        75,
        z,
        gap ? 7 : 0,
      )
  }
}
function lancet(x, y, w) {
  return sides
    .flatMap((s) =>
      series(13, (i) => {
        const a = ((s < 0 ? i : 12 - i) * PI) / 36
        return [x + s * (2 * w * cos(a) - w), y + 2 * w * sin(a)]
      }),
    )
    .filter((_, i) => i !== 13)
}
function frame(w, y, m, width, z, count, gap) {
  arch(0, y, w, m, width, z, count, gap)
  for (const s of sides) slab(m, s * (w + width / 2), y / 2, width, y, 68, z, 6)
}
part('Window')
slab('Midnight', 0, 2250, 3180, 2560, 63, 81)
cut(
  'Midnight',
  lancet(0, 3530, 1590).map(([x, y]) => [x, 3530 + (y - 3530) * 0.89]),
  63,
  81,
)
for (const s of sides) {
  const x = s * 720
  const w = 602,
    y = 3040
  cut('Azure', lancet(x, y, w), 85, 108)
  // Interleave the two ranks of lozenges, leaving narrow dark lead cames.
  slab('Iron', x, 2050, w * 2, 1980, 83, 101)
  for (let j = 0; j <= 8; j++)
    for (let i = -4; i <= 4; i++) {
      if ((j + i) % 2) continue
      const a = x + i * 117,
        b = 1320 + j * 220
      const mat =
        j === 0 || j === 8
          ? 'Honey'
          : Math.abs(i) === 4
            ? 'Midnight'
            : Math.abs(i) === 2 && j === 4
              ? 'Garnet'
              : i === 0 || (j === 3 && i * s === -1)
                ? 'Mist'
                : 'Azure'
      cut(
        mat,
        [
          [a - 108, b],
          [a, b - 207],
          [a + 108, b],
          [a, b + 207],
        ],
        101,
        117,
        3,
      )
    }
  star('Light', x, 3540, 232, 118)
  arch(x, y, w, 'Chalk', 96, 197)
  for (const t of sides) slab('Clay', x + t * (w + 48), 2010, 96, 2060, 85, 197, 10)
}
rosette(4760, 534, 145)
slab('Clay', 0, 1025, 3450, 170, 33, 305, 32)
for (const [w, m, b, z, g] of [
  [1590, 'Clay', 103, 208, 0],
  [1693, 'Bronze', 49, 231, 0],
  [1742, 'Chalk', 85, 264, 0],
  [1827, 'Ash', 319, 207, 0.022],
  [2146, 'Clay', 94, 247, 0],
]) {
  arch(0, 3530, w, m, b, z, 11, g)
  for (const s of sides) slab(m, s * (w + b / 2), 2300, b, 2460, 62, z, 10)
}
for (const s of sides) {
  post('Clay', s * 1980, 200, [
    [1060, 180],
    [1210, 180],
    [1320, 113],
    [3290, 113],
    [3400, 182],
    [3540, 182],
  ])
  post('Chalk', s * 1980, 200, [
    [3230, 115],
    [3270, 146],
    [3310, 146],
    [3350, 117],
  ])
}

// Branch the tracery into the main rose and the hood moulding.
for (const s of sides) {
  const x = s * 720
  for (const y of [1174, 2990]) slab('Bronze', x, y, 1198, 64, 109, 155, 9)
  for (const t of sides) {
    slab('Brass', x + 563 * t, 2070, 21, 1770, 116, 145, 4)
    wire(
      'Clay',
      series(13, (j) => {
        const u = j / 12
        return [
          x + s * t * (t === 1 ? 595 : 293) * u,
          4166 + u * (t === 1 ? 452 : 345) + 96 * sin(PI * u),
          131,
          48 - 10 * u,
        ]
      }),
      45,
    )
  }
  ring('Brass', x, 3540, 246, 18, 111, 26, 32)
  for (let i = 0; i < 8; i++)
    cut('Mist', circle(x + 289 * cos((i * PI) / 4), 3540 + 289 * sin((i * PI) / 4), 25, 8), 109, 117)
}
ring('Clay', 0, 4760, 578, 55, 84, 70, 48)
wire(
  'Clay',
  [
    [0, 5306, 125],
    [0, 6000, 125],
  ],
  43,
)
for (const y of [1210, 2940, 3190])
  post('Chalk', 0, 168, [
    [y - 34, 69],
    [y - 14, 89],
    [y + 24, 89],
    [y + 44, 69],
  ])
post('Clay', 0, 168, [
  [1120, 95],
  [1240, 68],
  [2870, 68],
  [3140, 82],
  [3530, 40],
])
part('Gateway')
frame(1080, 2290, 'Bronze', 65, 210)
frame(1145, 2290, 'Chalk', 110, 268)
frame(1255, 2290, 'Ash', 262, 219, 9, 0.024)
frame(1517, 2290, 'Clay', 72, 251)
cut('Iron', lancet(0, 2290, 1080), -700, 86)
slab('Iron', 0, 1145, 2160, 2290, -700, 86)
function head(x) {
  return 2290 + sqrt(2160 ** 2 - (1080 + Math.abs(x)) ** 2)
}
for (let i = -6; i < 6; i++) {
  const a = i * 180 + 6,
    b = a + 168
  cut(
    i % 2 ? 'Oak' : 'Walnut',
    [
      [a, 0],
      [b, 0],
      [b, head(b)],
      [a, head(a)],
    ],
    82,
    127,
    6,
  )
}
for (const s of sides) {
  post('Clay', s * 1385, 205, [
    [0, 204],
    [265, 204],
    [330, 175],
    [390, 139],
    [460, 110],
    [2040, 110],
    [2150, 180],
    [2320, 180],
  ])
  for (const y of [430, 2000, 2280])
    post('Brass', s * 1385, 205, [
      [y, 150],
      [y + 36, 150],
    ])
  for (const y of [500, 1950]) {
    cut(
      'Bronze',
      [
        [s * 1080, y - 85],
        [s * 1080, y + 85],
        [s * 400, y + 42],
        [s * 265, y],
        [s * 400, y - 42],
      ],
      126,
      159,
    )
  }
}
hinges()
rosette(2950, 495, 145, true)
for (const s of sides) slab('Honey', s * 1056, 1145, 32, 2290, 130, 167)
arch(0, 2290, 1040, 'Honey', 32, 169)

// Clustered shafts, foliated capitals and a small hexagonal lantern.
part('Pier')
for (const s of sides)
  for (const t of sides) {
    post(
      'Ash',
      s * 235,
      t * 235,
      [
        [0, 265],
        [265, 265],
        [388, 210],
        [468, 152],
        [5520, 152],
        [5760, 234],
        [5940, 234],
      ],
      10,
    )
    for (const y of [520, 3230, 5460])
      post(
        'Clay',
        s * 235,
        t * 235,
        [
          [y, 154],
          [y + 26, 182],
          [y + 90, 182],
          [y + 113, 154],
        ],
        10,
      )
  }
post(
  'Dusk',
  0,
  0,
  [
    [0, 570],
    [310, 570],
    [430, 485],
    [550, 420],
    [5500, 420],
    [5810, 532],
    [6000, 532],
    [6080, 495],
    [6270, 590],
    [7000, 590],
  ],
  8,
)
for (const y of [450, 3300, 5900, 6230])
  post(
    'Bronze',
    0,
    0,
    [
      [y, 480],
      [y + 32, 520],
      [y + 66, 520],
      [y + 93, 480],
    ],
    8,
  )
for (let i = 0; i < 12; i++) {
  const a = (PI * i) / 6
  post(
    'Chalk',
    480 * cos(a),
    480 * sin(a),
    [
      [5600, 26],
      [5890, 117],
      [6020, 75],
      [6070, 7],
    ],
    6,
  )
}
// Engaged colonnettes and a pair of acanthus curls below each capital.
for (const s of sides) {
  post(
    'Clay',
    s * 188,
    346,
    [
      [324, 87],
      [475, 79],
      [596, 48],
      [5370, 48],
      [5530, 79],
      [5660, 96],
    ],
    12,
  )
  scroll('Clay', s * 209, 5710, 437, s, 1, 167, 42)
}
part('Lamp')
slab('Iron', 0, 3090, 91, 84, -134, 306, 15)
for (const s of sides) {
  wire(
    'Brass',
    [
      [s * 166, 3110, 419],
      [s * 164, 2920, 454],
      [s * 109, 2804, 447],
      [0, 2684, 460],
    ],
    10,
  )
  scroll('Bronze', s * 116, 3150, 425, s, 1, 92, 16)
}
for (const y of [2590, 3080, 3150])
  post(
    'Ormolu',
    0,
    304,
    [
      [y - 12, 225],
      [y + 11, 225],
    ],
    6,
  )
post(
  'Brass',
  0,
  304,
  [
    [2202, 3],
    [2290, 58],
    [2345, 30],
  ],
  10,
)
slab('Bronze', 0, 3000, 205, 630, 0, 126, 24, 68)
post(
  'Iron',
  0,
  304,
  [
    [2280, 12],
    [2430, 81],
    [2550, 216],
    [2610, 216],
    [2660, 171],
  ],
  6,
)
post(
  'Light',
  0,
  304,
  [
    [2610, 144],
    [3100, 194],
  ],
  6,
)
post(
  'Bronze',
  0,
  304,
  [
    [3070, 221],
    [3150, 221],
    [3320, 78],
    [3380, 67],
    [3510, 8],
  ],
  6,
)
for (let i = 0; i < 6; i++) {
  const a = (PI * (i + 0.5)) / 3
  post(
    'Iron',
    185 * cos(a),
    304 + 185 * sin(a),
    [
      [2600, 19],
      [3100, 19],
    ],
    6,
  )
}
star('Bronze', 0, 2850, 109, 486)
cut('Honey', circle(0, 2850, 33, 8), 493, 510)

part('Paving', true)
slab('Grout', 0, 0, 5800, 5800, -90, -29)
for (let i = -4; i < 4; i++)
  for (let j = -4; j < 4; j++) {
    const x = (i + 0.5) * 725,
      y = (j + 0.5) * 725
    const m = ['Flint', 'Pearl', 'Pewter', 'Flint'][Math.floor(random() * 4)]
    slab(m, x, y, 716, 716, -40, -random() * 5, 13, 111 + random() * 8)
  }
// Split edge diamonds at the module seam.
for (let i = -4; i <= 4; i++)
  for (let j = -4; j <= 4; j++) {
    const x = i * 725,
      y = j * 725
    const poly = [
      [0, -111],
      [111, 0],
      [0, 111],
      [-111, 0],
    ].filter(([u, v]) => Math.abs(x + u) <= 2900 && Math.abs(y + v) <= 2900)
    if (poly.length === 2) poly.push([0, 0])
    cut(
      'Slate',
      poly.map(([u, v]) => [x + u, y + v]),
      -38,
      -2,
      5,
    )
    if (Math.abs(i) === 2 && Math.abs(j) === 2) {
      ring('Bronze', x, y, 74, 9, -3, 4, 12)
      star('Brass', x, y, 68, -3, 4)
    }
  }

part('Vault', true)
// The underside of each vault is generated facing up, then turned over at assembly.
for (let i = 0; i < 4; i++) {
  const p = (u, v, d) =>
    [
      [u, v, d],
      [-v, u, d],
      [-u, -v, d],
      [v, -u, d],
    ][i]
  // Share each course with its neighbours. Separate strips preserve the
  // creases where the moulding meets the web and along each rib profile.
  const angles = series(37, (j) => 0.04 + ((PI / 2 - 0.04) * j) / 36)
  const path = (side, inset, depth) =>
    angles.map((angle) => {
      const span = 2900 * sin(angle)
      return p(side * (span - inset), span, depth - 1850 * cos(angle))
    })
  vaultStrip('Slate', path(1, 0, 0), path(-1, 0, 0))
  for (const side of sides) {
    const strip = (mat, a, b) => (side > 0 ? vaultStrip(mat, b, a) : vaultStrip(mat, a, b))
    strip('Clay', path(side, 105, -12), path(side, 105, 100))
    strip('Chalk', path(side, 105, 100), path(side, 58, 142))
    strip('Ash', path(side, 58, 142), path(side, 0, 152))
  }
}
cut('Bronze', circle(0, 0, 355, 16), -1930, -1580)
ring('Brass', 0, 0, 344, 31, -1581, 27)
star('Brass', 0, 0, 304, -1580)
cut('Bronze', circle(0, 0, 129, 12), -1574, -1520, 20)
cut('Honey', circle(0, 0, 72, 12), -1520, -1497, 9)

hourglass()

part('Runner', true)
slab('Velvet', 0, 0, 3600, 22000, 0, 32, 12)
for (const s of sides) {
  slab('Hem', s * 1540, 0, 346, 21998, 30, 36)
  for (const x of [1360, 1410, 1670, 1740]) slab('Brass', s * x, 0, 22, 21998, 32, 39)
  for (let j = -20; j < 20; j++) star('Brass', s * 1540, (j + 0.5) * 550, 111, 35, 4)
  for (let i = -44; i < 44; i++) slab('Bronze', (i + 0.5) * 40, s * 11042, 23, 105, 3, 21)
}

textile()
dais()

// Hammer braces under each end of the timber, gold bosses at the mortises.
part('Beam')
slab('Oak', 0, -113, 29000, 298, -172, 172, 18)
slab('Bronze', 0, -262, 29000, 62, -194, 194, 14)
slab('Walnut', 0, -320, 29000, 70, -147, 147, 8)
for (const s of sides) {
  cut(
    'Oak',
    [
      [s * 14460, -1800],
      [s * 14460, -1420],
      [s * 12420, -246],
      [s * 11720, -246],
    ],
    -99,
    99,
    18,
  )
  cut(
    'Bronze',
    [
      [s * 14460, -1840],
      [s * 14460, -1780],
      [s * 11720, -246],
      [s * 11630, -246],
    ],
    -113,
    113,
  )
  for (const t of sides) {
    wire(
      'Oak',
      series(14, (j) => [
        s * (11800 + 2400 * sin((j * PI) / 26)),
        -310 - 1370 * (1 - cos((j * PI) / 26)),
        t * 109,
      ]),
      63,
    )
    scroll('Bronze', s * 13300, -625, 148 * t, s, -1, 246, 34)
  }
  for (let i = 0; i < 2; i++) {
    const x = s * (2900 + i * 5800)
    slab('Bronze', x, -208, 364, 406, -230, 230, 16)
    post(
      'Brass',
      x,
      0,
      [
        [-590, 9],
        [-461, 98],
        [-396, 100],
      ],
      8,
    )
  }
}

part('Wheel', true)
for (const [mat, r, w, z, d] of [
  ['Bronze', 1160, 116, -105, 210],
  ['Brass', 1188, 170, 80, 46],
  ['Brass', 1188, 170, -126, 46],
  ['Bronze', 676, 95, -605, 163],
  ['Brass', 707, 147, -630, 45],
  ['Brass', 707, 147, -456, 45],
])
  ring(mat, 0, 0, r, w, z, d, 32)

part('Candles')
for (let j = 0; j < 16; j++) {
  const a = (j * PI) / 8
  const x = 1100 * cos(a),
    z = 1100 * sin(a)
  post(
    'Brass',
    x,
    z,
    [
      [-383, 4],
      [-265, 49],
      [-208, 42],
      [-170, 18],
      [-112, 28],
    ],
    8,
  )
  post(
    'Brass',
    1184 * cos(a),
    1184 * sin(a),
    [
      [-80, 3],
      [0, 40],
      [80, 3],
    ],
    8,
  )
}

post(
  'Bronze',
  0,
  0,
  [
    [-1190, 13],
    [-850, 116],
    [-680, 114],
    [-480, 48],
    [1430, 32],
    [1650, 190],
  ],
  10,
)
post(
  'Light',
  0,
  0,
  [
    [-930, 45],
    [-660, 188],
    [-120, 101],
  ],
  8,
)
for (let i = 0; i < 16; i++) {
  const angle = (i * PI) / 8
  for (const [r, y] of [
    [1100, 120],
    [630, -420],
  ]) {
    if (r === 630 && i % 2) continue
    const x = r * cos(angle),
      z = r * sin(angle),
      h = y + 250 + random() * 210
    post(
      'Bronze',
      x,
      z,
      [
        [y - 287, 15],
        [y - 235, 65],
        [y, 65],
        [y + 70, 99],
      ],
      8,
    )
    post(
      'Chalk',
      x,
      z,
      [
        [y + 52, 47],
        [h, 47],
      ],
      8,
    )
    post(
      'Light',
      x,
      z,
      [
        [h, 16],
        [h + 61, 52],
        [h + 112, 38],
        [h + 195, 3],
      ],
      6,
    )
  }
  if (i % 4 === 0) {
    // Inclined iron ties from the hub to the outer wheel and on to the inner wheel.
    for (const [start, end] of [
      [
        [75, 1350],
        [1100, 5],
      ],
      [
        [1100, 5],
        [630, -515],
      ],
      [
        [630, -515],
        [0, -700],
      ],
    ]) {
      const row = ([r, y]) =>
        series(6, (j) => [
          r * cos(angle) + 23 * cos((j * PI) / 3),
          y,
          r * sin(angle) - 23 * sin((j * PI) / 3),
        ])
      tie('Bronze', [row(end), row(start)])
    }
  }
}

// Folded velvet pennon with a gilt hem and appliqué star.
part('Pennon')
slab('Brass', 0, 0, 1320, 69, -280, 78, 15)
for (const s of sides) slab('Bronze', s * 522, -31, 66, 215, -306, 88, 16)
for (let i = 0; i < 12; i++) {
  const fold = (j) => [
    j * 91 - 546,
    -1320 + Math.abs(j - 6) * 74 + 13 * sin((j * PI) / 3),
    80 + cos((j * PI) / 2) * 51,
  ]
  const [a, b, c] = fold(i),
    [x, y, z] = fold(i + 1)
  cloth('Velvet', [
    [a, -18, c],
    [a, b, c],
    [x, y, z],
    [x, -18, z],
  ])
  cloth('Brass', [
    [a, b + 104, c + 4],
    [a, b + 64, c + 4],
    [x, y + 64, z + 4],
    [x, y + 104, z + 4],
  ])
}
for (const s of sides) {
  post('Brass', s * 626, 41, [
    [-217, 6],
    [-140, 52],
    [-58, 18],
    [22, 49],
    [117, 6],
  ])
  slab('Silk', s * 520, -461, 26, 803, 105, 137, 4)
}
ring('Silk', 0, -528, 259, 17, 132, 7)
star('Brass', 0, -528, 364, 134)
post(
  'Silk',
  0,
  39,
  [
    [-1530, 47],
    [-1430, 14],
    [-1404, 28],
    [-1312, 16],
  ],
  8,
)
cut('Honey', circle(0, -528, 62, 12), 141, 155)
export default operations(palette)
