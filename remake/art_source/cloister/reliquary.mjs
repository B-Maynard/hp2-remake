import { shield, heraldry } from './heraldry.mjs'
import { part, stack, post, cut, circle, wire, scroll, series, PI, sin, cos } from './masonry.mjs'

const sides = [-1, 1]
const lathe = (mat, profile, n = 32) => post(mat, 0, 0, profile, n)

function foot() {
  lathe(
    'Marble',
    [
      [0, 482],
      [65, 482],
      [92, 462],
      [108, 435],
      [149, 435],
      [172, 406],
      [230, 373],
      [280, 357],
      [850, 305],
      [916, 317],
      [954, 353],
      [1005, 428],
      [1038, 437],
      [1146, 437],
      [1196, 457],
      [1227, 457],
    ],
    24,
  )
  for (const [y, r] of [
    [97, 441],
    [240, 369],
    [861, 316],
    [993, 425],
    [1154, 439],
  ]) {
    lathe('Ormolu', [
      [y - 13, r - 12],
      [y - 6, r + 9],
      [y + 4, r + 9],
      [y + 13, r - 12],
    ])
  }
  for (let j = 0; j < 16; j++) {
    const a = (PI * (j + 0.5)) / 8
    const radii = [
      [250, 360, 12],
      [290, 351, 29],
      [335, 346, 19],
      [790, 305, 17],
      [836, 303, 28],
      [860, 302, 15],
    ]
    stack(
      'Bronze',
      radii.map(([y, r, w]) =>
        series(7, (i) => [r * sin(a) + w * cos((i * 2 * PI) / 7), y, r * cos(a) - w * sin((i * 2 * PI) / 7)]),
      ),
    )
  }
  // Graduated polished lip with a band of enamel.
  lathe('Enamel', [
    [1035, 439],
    [1133, 439],
  ])
  lathe('Bronze', [
    [1162, 430],
    [1180, 475],
    [1210, 481],
    [1226, 479],
    [1243, 437],
    [1277, 405],
    [1298, 318],
  ])
  lathe('Ormolu', [
    [1190, 480],
    [1205, 489],
    [1220, 478],
  ])
  for (let j = 0; j < 24; j++) {
    const a = (j * PI) / 12
    post(
      'Ormolu',
      439 * cos(a),
      439 * sin(a),
      [
        [1045, 3],
        [1085, 22],
        [1125, 3],
      ],
      6,
    )
  }
}

function body() {
  // Outer curve of the blown vessel. The outer throat narrows to 58 mm.
  const half = [
    [0, 29],
    [55, 31],
    [102, 44],
    [154, 73],
    [221, 125],
    [302, 191],
    [378, 246],
    [443, 279],
    [507, 298],
    [566, 304],
    [618, 302],
    [674, 289],
    [724, 268],
    [764, 234],
    [798, 189],
    [826, 126],
    [838, 81],
  ]
  lathe(
    'Crystal',
    [
      ...half
        .slice(1)
        .reverse()
        .map(([y, r]) => [2160 - y, r]),
      ...half.map(([y, r]) => [2160 + y, r]),
    ],
    48,
  )
  lathe('Ormolu', [
    [2124, 34],
    [2130, 48],
    [2140, 49],
    [2149, 38],
    [2171, 38],
    [2180, 49],
    [2191, 48],
    [2196, 34],
  ])
  for (const s of sides) {
    const socket = [
      [746, 243],
      [762, 254],
      [775, 252],
      [790, 233],
      [805, 229],
      [821, 239],
      [851, 239],
      [883, 272],
    ]
    lathe(
      'Bronze',
      (s < 0 ? socket.reverse() : socket).map(([y, r]) => [2160 + s * y, r]),
    )
    lathe('Ormolu', [
      [2160 + s * 768 - 9, 255],
      [2160 + s * 768, 263],
      [2160 + s * 768 + 9, 255],
    ])
  }
  // A heap of loose brilliant-cut stones with a raised center and a stream in the neck.
  const pile = [
    [1385, 144],
    [1439, 210],
    [1490, 244],
    [1542, 266],
    [1594, 269],
    [1648, 246],
    [1681, 210],
    [1707, 164],
    [2250, 17],
    [2300, 38],
    [2350, 78],
    [2400, 111],
    [2451, 151],
    [2503, 187],
    [2554, 223],
    [2605, 252],
    [2656, 267],
    [2707, 270],
  ]
  for (const heap of [pile.slice(0, 8), pile.slice(8)])
    lathe(
      'Heart',
      heap.map(([y, r]) => [y, r * 0.91]),
      24,
    )
  // Reserve clearance at the sloping shoulders, including the chord between
  // adjacent segments of the vessel. Keep the facets inside the glass.
  function fit(x, y, z) {
    const h = Math.abs(y - 2160)
    const j = half.findIndex(([height]) => height >= h)
    const [a, r] = half[Math.max(0, j - 1)]
    const [b, s] = half[Math.max(1, j)]
    const clearance = (r + ((s - r) * (h - a)) / (b - a)) * cos(PI / 48) - 6
    const k = Math.min(1, clearance / Math.hypot(x, z))
    return [x * k, y, z * k]
  }
  let index = 0
  function jewel(x, y, z, r) {
    const phase = index++ * 2.39996
    const material = index % 7 === 0 ? 'Flash' : index % 3 === 0 ? 'Heart' : 'Jewels'
    stack(
      material,
      [
        [-0.88, 0.11],
        [-0.02, 1],
        [0.19, 1],
        [0.66, 0.54],
      ].map(([h, w]) =>
        series(6, (i) => {
          const a = (i * PI) / 3 + phase
          return fit(x + r * w * cos(a), y + r * (h + 0.29 * sin(a + phase)), z - r * w * sin(a))
        }),
      ),
    )
  }
  function strand(y, radius) {
    const n = Math.max(1, Math.round((2 * PI * radius) / 56))
    for (let j = 0; j < n; j++) {
      const a = (j * 2 * PI) / n + y * 0.16
      jewel(
        radius * sin(a),
        y + sin(5 * a) * 8 + 5 * cos(index * 7),
        radius * cos(a),
        Math.min(radius + 1, 28 + 3 * cos(7 * a)),
      )
    }
  }
  for (const [y, r] of pile) strand(y, r)
  strand(1619, 263)
  strand(1661, 229)
  for (let i = 0; i < 5; i++) {
    strand(2720, 225 - 53 * i)
    strand(1715 + i * 12, 126 - 29 * i)
  }
  for (let i = 0; i < 13; i++) jewel(4 * sin(i * 3), 1790 + i * 36, 2 * cos(i), 12 + 4 * sin(i * 0.4))
}

function frame() {
  // Tapered side spindles with turned knops and pierced scrolls. Leave the sightline clear.
  for (const s of sides) {
    const x = s * 383
    post(
      'Bronze',
      x,
      0,
      [
        [1222, 71],
        [1268, 74],
        [1310, 62],
        [1370, 42],
        [1470, 30],
        [2040, 22],
        [2115, 34],
        [2205, 34],
        [2280, 22],
        [2850, 30],
        [2950, 42],
        [3010, 62],
        [3080, 71],
      ],
      16,
    )
    for (const y of [1335, 2160, 2985]) {
      post(
        'Ormolu',
        x,
        0,
        [
          [y - 72, 35],
          [y - 56, 57],
          [y - 37, 53],
          [y - 30, 38],
          [y, 60],
          [y + 30, 38],
          [y + 37, 53],
          [y + 56, 57],
          [y + 72, 35],
        ],
        16,
      )
    }
    for (const t of sides) {
      wire(
        'Ormolu',
        series(19, (i) => {
          const u = i / 18
          return [s * (382 + 98 * sin(u * PI)), 2160 + 725 * t * u, 0, 10 + 6 * sin(u * PI)]
        }),
        13,
      )
      scroll('Ormolu', s * 307, 2160 + 147 * t, 32, s, t, 84, 14)
      scroll('Bronze', s * 425, 2160 + 578 * t, 12, s, -t, 43, 11)
      wire(
        'Ormolu',
        [
          [s * 379, 2160 + t * 130, 30],
          [s * 362, 2160 + t * 72, 30],
          [s * 318, 2160 + t * 38, 30],
          [s * 266, 2160, 30],
        ],
        12,
      )
    }
    cut('Ormolu', circle(s * 283, 2160, 51, 16), -10, 42, 6)
    cut('Jewels', circle(s * 283, 2160, 36, 10), 42, 66, 11)
  }
  lathe('Bronze', [
    [2990, 261],
    [3016, 354],
    [3048, 433],
    [3077, 458],
    [3114, 458],
    [3140, 418],
    [3200, 391],
    [3250, 349],
    [3300, 284],
    [3337, 202],
    [3359, 112],
    [3373, 70],
  ])
  lathe('Ormolu', [
    [3059, 451],
    [3071, 470],
    [3092, 473],
    [3104, 447],
  ])
  for (let i = 0; i < 16; i++) {
    const a = (PI * i) / 8
    wire(
      'Ormolu',
      [
        [3104, 430],
        [3180, 404],
        [3250, 350],
        [3300, 283],
        [3337, 201],
        [3366, 81],
      ].map(([y, r]) => [r * sin(a), y, r * cos(a)]),
      12,
      6,
    )
  }
  lathe(
    'Ormolu',
    [
      [3348, 95],
      [3377, 115],
      [3400, 116],
      [3412, 80],
      [3445, 56],
      [3472, 47],
      [3490, 72],
      [3502, 69],
    ],
    24,
  )
  lathe(
    'Jewels',
    [
      [3498, 38],
      [3564, 87],
      [3605, 80],
      [3684, 8],
    ],
    8,
  )
  lathe(
    'Ormolu',
    [
      [3497, 59],
      [3545, 88],
      [3551, 88],
    ],
    16,
  )
  lathe(
    'Ormolu',
    [
      [3652, 43],
      [3662, 44],
      [3705, 7],
    ],
    16,
  )
  shield()
}

export function hourglass() {
  part('Hourglass')
  foot()
  body()
  frame()
  heraldry()
}
