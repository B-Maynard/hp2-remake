// Independent scenery modules in millimetres, facing +Z. Build with Forma model_batch.
import {
  part,
  series,
  random,
  stack,
  wire,
  slab,
  post,
  ring,
  cut,
  star,
  cloth,
  operations,
  sin,
  cos,
  PI,
} from '../cloister/masonry.mjs'
const palette = {
  Lime: ['#998e7c'],
  Ash: ['#645e60'],
  Shadow: ['#323342'],
  Lead: ['#303343', 0.59, 0.24],
  Bronze: ['#ac7a40', 0.53, 0.38],
  Gold: ['#daa554', 0.5, 0.32],
  Amber: ['#ffd491', 0.7, 0, '#f2a24d'],
  Moss: ['#4c632f'],
  Sage: ['#809052'],
  Ivy: ['#304831'],
  Bark: ['#674532'],
  Oak: ['#74432a'],
  Wine: ['#843e34'],
  Sea: ['#305355'],
  Indigo: ['#3e4053'],
  Cream: ['#ece1bf'],
  Glass: ['#233344', 0.4, 0.15],
  Blue: ['#498da6', 0.52, 0.1],
  Mist: ['#8796b0'],
  Brick: ['#804f3d'],
}
const sides = [-1, 1]
const tau = PI * 2
part('Coping')
slab('Ash', 0, -130, 1000, 180, -500, 500, 25)
slab('Lime', 0, -10, 1000, 135, -540, 540, 27)
slab('Shadow', 0, -242, 1000, 55, -485, 485, 9)

part('Pier')
slab('Ash', 0, 2450, 510, 4900, -180, 205, 38)
for (const s of sides)
  post(
    'Lime',
    s * 212,
    165,
    [
      [0, 112],
      [420, 112],
      [500, 85],
      [4400, 85],
      [4520, 118],
      [4750, 118],
    ],
    8,
  )
for (const [y, w, h] of [
  [180, 810, 360],
  [415, 696, 132],
  [4440, 660, 100],
  [4660, 815, 270],
  [4840, 912, 113],
])
  slab('Lime', 0, y, w, h, -230, w * 0.46, 32)
post(
  'Ash',
  0,
  80,
  [
    [4890, 383],
    [4990, 294],
    [5450, 185],
    [5790, 32],
  ],
  8,
)
post(
  'Bronze',
  0,
  80,
  [
    [5690, 50],
    [5760, 74],
    [5930, 10],
  ],
  8,
)

part('Lancet')
const arch = [
  [-640, 0],
  [-640, 1510],
  [-596, 1820],
  [-468, 2080],
  [-254, 2330],
  [0, 2520],
  [254, 2330],
  [468, 2080],
  [596, 1820],
  [640, 1510],
  [640, 0],
]
cut('Shadow', arch, -50, 36)
for (const s of sides) {
  const pane = arch.slice(0, 6).map(([x, y]) => [s * (x * 0.88 - 10), y * 0.944 + 32])
  cut('Glass', pane, 36, 46)
  for (let i = 0; i < 4; i++) slab('Amber', s * 284, 266 + i * 330, 408, 289, 45, 51)
  cut(
    'Amber',
    [
      [s * 80, 1450],
      [s * 487, 1450],
      [s * 445, 1690],
      [s * 301, 1920],
      [s * 118, 1690],
    ],
    45,
    51,
  )
  slab('Lead', s * 282, 978, 23, 1720, 50, 69)
  wire(
    'Ash',
    [
      [s * 565, 1260, 101],
      [s * 540, 1630, 101],
      [s * 448, 1830, 101],
      [s * 291, 1990, 101],
      [s * 96, 1790, 101],
      [0, 1530, 101],
    ],
    52,
  )
}
wire(
  'Lime',
  arch.map(([x, y]) => [x, y, 72]),
  107,
  8,
)
wire(
  'Ash',
  arch.map(([x, y]) => [x * 1.19, y * 1.065, 38]),
  48,
  6,
)
post(
  'Lime',
  0,
  88,
  [
    [0, 73],
    [1460, 73],
    [1580, 114],
  ],
  8,
)
ring('Lime', 0, 2130, 186, 43, 47, 80, 16)
star('Gold', 0, 2130, 142, 129, 6)
slab('Lime', 0, -40, 1810, 175, -80, 310, 45)

part('Crest')
for (let i = 0; i < 13; i++) {
  const point = (a, r) => [cos(a) * r, sin(a) * r]
  const a = (PI * i) / 13 + 0.003,
    b = a + PI / 13 - 0.006
  cut(
    i % 2 ? 'Ash' : 'Lime',
    [point(a, 1000), point(a, 1240), point(b, 1240), point(b, 1000)],
    -64,
    168,
    17,
  )
}
cut(
  'Ash',
  [
    [-132, 1290],
    [132, 1290],
    [81, 935],
    [0, 851],
    [-81, 935],
  ],
  -69,
  214,
  20,
)
star('Gold', 0, 1088, 97, 215)

part('Lantern')
slab('Lead', 0, 95, 154, 580, -54, 95, 19, 44)
wire(
  'Bronze',
  [
    [0, 230, 52],
    [0, 331, 240],
    [0, 341, 365],
    [0, 213, 365],
  ],
  21,
  7,
)
post(
  'Lead',
  0,
  365,
  [
    [-365, 12],
    [-254, 72],
    [-203, 136],
    [-167, 136],
    [128, 169],
    [159, 212],
    [232, 84],
    [274, 28],
  ],
  8,
)
post(
  'Amber',
  0,
  365,
  [
    [-161, 145],
    [125, 180],
  ],
  8,
)
for (let i = 0; i < 8; i++) {
  const a = (i * tau) / 8 + PI / 8
  wire(
    'Bronze',
    [
      [145 * cos(a), -185, 365 + 145 * sin(a)],
      [185 * cos(a), 137, 365 + 185 * sin(a)],
    ],
    15,
    5,
  )
}

part('Basin')
post(
  'Ash',
  0,
  0,
  [
    [-120, 755],
    [40, 809],
    [163, 994],
    [282, 1028],
    [323, 1042],
  ],
  24,
)
post(
  'Lime',
  0,
  0,
  [
    [146, 984],
    [172, 1042],
    [206, 1042],
    [231, 1009],
    [286, 1063],
    [349, 1063],
    [380, 999],
  ],
  24,
)
for (let i = 0; i < 16; i++) {
  const a = (tau * i) / 16
  post(
    'Bronze',
    939 * cos(a),
    939 * sin(a),
    [
      [62, 14],
      [172, 87],
      [305, 77],
      [428, 23],
    ],
    6,
  )
}

part('Turret')
post(
  'Ash',
  0,
  0,
  [
    [-240, 1140],
    [0, 1300],
    [260, 1360],
    [430, 1230],
  ],
  12,
)
post(
  'Lead',
  0,
  0,
  [
    [428, 1510],
    [708, 1200],
    [1210, 1000],
    [3200, 163],
    [3930, 27],
  ],
  12,
)
for (let i = 0; i < 5; i++) {
  const r = 1060 - 163 * i,
    y = 1150 + i * 387
  post(
    'Ash',
    0,
    0,
    [
      [y, r],
      [y + 78, r - 19],
    ],
    12,
  )
}
post(
  'Bronze',
  0,
  0,
  [
    [3600, 65],
    [3810, 134],
    [3920, 72],
    [4360, 9],
  ],
  8,
)

// Rippling flutes along the trunk. Roots and boughs have their pivots inside the trunk.
part('Trunk')
stack(
  'Bark',
  series(17, (i) =>
    series(48, (j) => {
      const a = (tau * j) / 48 + i * 0.037 + 0.038 * sin(i * 0.83)
      const r =
        (i === 0 ? 2950 : 2020 + 670 * Math.exp(-i * 0.55) - i * 38) *
        (1 + 0.072 * sin(j * 1.57 + i * 0.25) + 0.067 * cos(j * 0.92))
      return [r * cos(a) + 293 * sin(i * 0.46), i * 712 - 180, -r * sin(a) + 251 * cos(i * 0.53)]
    }),
  ),
)
part('Root')
wire(
  'Bark',
  [
    [1200, 2520, 0, 1020],
    [2080, 1430, 204, 924],
    [2590, 656, 416, 682],
    [3540, 346, 154, 455],
    [4230, 116, -119, 254],
    [5030, -85, 86, 52],
  ],
  0,
  11,
)
wire(
  'Bark',
  [
    [3040, 401, 321, 394],
    [3660, 182, 969, 263],
    [4310, -80, 1299, 63],
  ],
  0,
  8,
)
part('Limb')
wire(
  'Bark',
  [
    [0, -520, 0, 1030],
    [1780, 483, 330, 951],
    [2770, 1380, 120, 670],
    [4560, 1990, -534, 472],
    [5560, 3112, -415, 295],
    [6620, 3460, 244, 162],
    [7540, 3390, 453, 55],
  ],
  0,
  12,
)
wire(
  'Bark',
  [
    [2870, 1340, 60, 499],
    [3700, 2680, 530, 377],
    [4110, 4070, 1270, 213],
    [5030, 4680, 1780, 43],
  ],
  0,
  10,
)
wire(
  'Bark',
  [
    [4460, 2010, -500, 380],
    [5690, 2380, -1770, 208],
    [6110, 3470, -2230, 56],
  ],
  0,
  9,
)
part('Crown')
for (const [x, y, z] of [
  [7110, 3420, 372],
  [6010, 3410, -2120],
  [4750, 4570, 1550],
  [5390, 2980, -470],
]) {
  for (let j = 0; j < 9; j++) {
    const a = (tau * j) / 9,
      len = 1100 + random() * 2050
    const points = series(7, (i) => {
      const d = 175 * Math.min(i, 3) + 183 * sin(i * 0.58)
      return [
        x + d * cos(a) + i * 64,
        y + 259 * sin(i * 0.76) - (len * i * i) / 36,
        z + d * sin(a),
        43 - i * 6,
      ]
    })
    wire('Bark', points, 0, 4)
    for (let i = 0; i < 6; i++) {
      const [u, v, w] = points[i]
      const s = i % 2 ? 1 : -1
      cloth(['Ivy', 'Moss', 'Sage'][Math.floor(random() * 3)], [
        [u, v, w],
        [u + s * 257, v - 97, w + 141],
        [u + s * 292, v - 512, w + 243],
        [u + s * 73, v - 307, w + 97],
      ])
    }
  }
}
part('Tuft')
for (let i = 0; i < 42; i++) {
  const a = random() * tau,
    x = (random() - 0.5) * 930,
    z = (random() - 0.5) * 480,
    h = 95 + random() * 352
  const dx = cos(a),
    dz = sin(a),
    t = 80 + random() * 174
  cloth(['Ivy', 'Moss', 'Sage'][i % 3], [
    [x, -42, z],
    [x + 42 * dz, h * 0.52, z - 42 * dx],
    [x + dx * t, h, z + dz * t],
    [x - 42 * dz, h * 0.42, z + 42 * dx],
  ])
}
part('Trail')
for (let j = 0; j < 6; j++) {
  let x = 180 * j - 450
  const n = 7 + Math.floor(random() * 13)
  const path = series(n, (i) => [x + 77 * sin(i + j), -i * 148, 82 + j * 9 + 17 * cos(i)])
  wire('Ivy', path, 11, 4)
  for (const [u, v, w] of path) {
    const s = random() > 0.5 ? 1 : -1
    cloth(random() > 0.55 ? 'Sage' : 'Moss', [
      [u, v, w],
      [u + s * 139, v + 29, w + 40],
      [u + s * 224, v - 181, w + 75],
      [u, v - 98, w + 54],
    ])
  }
}

// Bindings sit just proud of existing shelf faces.
part('Stacks')
for (let i = 0; i < 6; i++) {
  let x = -1240,
    y = i * 550
  slab('Oak', 0, y, 2660, 63, -50, 147, 14)
  while (x < 1150) {
    const w = 81 + random() * 98,
      h = 289 + random() * 184,
      z = 75 + random() * 62
    const m = ['Sea', 'Wine', 'Oak', 'Indigo', 'Wine'][Math.floor(random() * 5)]
    slab(m, x + w / 2, y + 29 + h / 2, w - 3, h, -32, z, 12)
    for (const k of [0.18, 0.79]) slab('Gold', x + w / 2, y + 29 + h * k, w - 23, 12, z - 5, z + 6)
    x += w
  }
}
for (const s of sides) slab('Oak', s * 1311, 1660, 82, 3320, -69, 195, 16)
slab('Oak', 0, 3308, 2690, 107, -75, 218, 19)

part('Sash')
for (const s of sides) {
  slab('Cream', s * 903, 0, 86, 1570, -70, 86, 10)
  slab('Cream', 0, s * 747, 1800, 80, -76, 86, 9)
  slab('Cream', s * 302, 0, 39, 1450, -60, 58)
}
slab('Cream', 0, 148, 1800, 52, -60, 65)
slab('Cream', 0, -796, 2050, 114, -115, 208, 17)
part('Chimney')
slab('Brick', 0, 436, 826, 1600, -292, 292, 22)
slab('Cream', 0, 1215, 926, 129, -340, 340, 18)
for (const s of sides)
  post(
    'Brick',
    s * 212,
    0,
    [
      [1250, 146],
      [1650, 128],
      [1680, 163],
      [1745, 163],
    ],
    10,
  )
part('Rug', true)
slab('Wine', 0, 0, 1360, 2280, 0, 10, 3)
for (const s of sides) {
  slab('Gold', s * 581, 0, 25, 2110, 9, 13)
  slab('Gold', 0, s * 1040, 1178, 30, 9, 13)
  for (let i = -3; i <= 3; i++) star('Cream', s * 494, 252 * i, 55, 11)
}
ring('Gold', 0, 0, 390, 29, 12, 3)
star('Sea', 0, 0, 337, 12)
star('Cream', 0, 0, 212, 20)

part('Town')
for (let i = 0; i < 7; i++) {
  const x = (i - 3) * 3400,
    h = 2640 + random() * 2550
  slab('Brick', x, h / 2, 3290, h, -2240, 2240)
  cut(
    'Lead',
    [
      [x - 1820, h],
      [x, h + 1600],
      [x + 1820, h],
    ],
    -2400,
    2400,
  )
  slab('Ash', x + 921, h + 752, 580, 1840, -740, -132)
  for (const s of sides) slab('Amber', x + s * 774, h - 882, 613, 872, 2236, 2252)
}
part('Cloud')
for (let j = 0; j < 8; j++) {
  const x = (j - 3.5) * 700,
    y = random() * 490,
    z = 1360 * cos(j * 2),
    r = 850 + random() * 700
  stack(
    'Mist',
    series(7, (i) =>
      series(12, (k) => {
        const a = (k * tau) / 12,
          b = (i - 3) * 0.49
        return [x + r * cos(a) * cos(b), y + sin(b) * r * 0.74, z - r * sin(a) * cos(b)]
      }),
    ),
  )
}

// Saloon faces +X. Wheel and headlight rings face the camera on both sides.
part('Saloon')
slab('Blue', 0, 0, 3860, 850, -841, 841, 83, 164)
slab('Glass', -187, 704, 2120, 744, -731, 731, 81, 192)
slab('Cream', -187, 1087, 2020, 125, -788, 788, 39, 59)
for (const s of sides) {
  slab('Cream', s * 1896, -219, 156, 164, -874, 874, 36)
  const z = s * 858
  slab('Cream', 0, 179, 3700, 58, z - 23, z + 23, 10)
  for (const x of [-1150, -211, 784]) slab('Blue', x, 725, 84, 611, z * 0.85 - 41, z * 0.85 + 41)
  for (const x of [-1236, 1210]) {
    for (const [m, r, d] of [
      ['Shadow', 386, 130],
      ['Cream', 246, 143],
      ['Lead', 196, 157],
      ['Ash', 103, 174],
    ]) {
      const poly = series(20, (j) => [x + r * cos((j * tau) / 20), -321 + r * sin((j * tau) / 20)])
      cut(m, poly, Math.min(z, z + s * d), Math.max(z, z + s * d), 15)
    }
  }
  for (const x of [-752, 214]) slab('Cream', x, 304, 173, 44, z - 21, z + 21, 9)
}
for (let i = 0; i < 5; i++) slab('Lead', 1930, 58 * i - 107, 64, 35, -406, 406, 6)

part('Gable')
cut(
  'Brick',
  [
    [-5000, 0],
    [0, 2450],
    [5000, 0],
  ],
  -2995,
  2995,
)
for (const s of sides)
  cut(
    'Roof',
    [
      [0, 2440],
      [s * 5470, -238],
      [s * 5470, -42],
      [0, 2636],
    ],
    -3350,
    3350,
  )
part('Grip')
wire(
  'Bark',
  [
    [0, -300, 4540, 580],
    [-680, -725, 2970, 420],
    [-890, -551, 1360, 295],
    [-181, -267, 261, 195],
    [365, -123, 141, 108],
    [539, 386, 112, 46],
  ],
  0,
  10,
)
wire(
  'Bark',
  [
    [-626, -291, 1006, 171],
    [-244, 100, 545, 114],
    [173, 278, 231, 55],
  ],
  0,
  8,
)
part('Spike')
wire(
  'Bark',
  [
    [0, -92, 0, 480],
    [-122, 530, 48, 507],
    [137, 1315, 174, 384],
    [202, 1952, -31, 292],
    [-80, 2660, -180, 144],
    [41, 3070, -240, 19],
  ],
  0,
  11,
)
wire(
  'Bark',
  [
    [103, 1420, 17, 232],
    [-326, 1724, -45, 162],
    [-515, 2300, 49, 18],
  ],
  0,
  8,
)
wire(
  'Bark',
  [
    [123, 2051, -21, 184],
    [493, 2368, 113, 109],
    [681, 2432, 234, 19],
  ],
  0,
  7,
)

part('Coffer')
for (const s of sides) {
  slab('Lead', s * 442, 309, 89, 622, -411, 411, 12)
  for (const y of [93, 307, 522])
    post(
      'Gold',
      s * 442,
      413,
      [
        [y - 18, 12],
        [y, 25],
        [y + 18, 12],
      ],
      7,
    )
}
for (const y of [45, 583]) slab('Bronze', 0, y, 1264, 68, -403, 403, 12)
part('Lid')
cut(
  'Oak',
  series(15, (i) => [628 * cos((i * PI) / 14), 238 * sin((i * PI) / 14)]),
  -398,
  398,
  14,
)
for (const s of sides) slab('Lead', s * 442, 119, 95, 246, -431, 431, 15)
slab('Bronze', 0, 40, 1301, 70, -423, 423, 12)

part('Warden')
post(
  'Ash',
  0,
  0,
  [
    [0, 465],
    [124, 465],
    [165, 416],
    [360, 270],
    [891, 339],
    [1104, 387],
    [1272, 202],
  ],
  10,
)
post(
  'Lime',
  0,
  0,
  [
    [743, 324],
    [954, 388],
    [1037, 388],
    [1235, 259],
  ],
  10,
)
for (const s of sides) {
  const shape = [
    [141, 770],
    [355, 1229],
    [850, 1610],
    [736, 1091],
    [813, 709],
    [512, 834],
    [393, 501],
  ]
  cut(
    'Ash',
    shape.map(([x, y]) => [x * s, y]),
    -327,
    -113,
    25,
  )
  for (const [x, y] of [
    [850, 1610],
    [813, 709],
    [393, 501],
  ]) {
    wire(
      'Lime',
      [
        [s * 267, 912, -105, 78],
        [s * 432, 1170, -96, 47],
        [s * x, y, -91, 17],
      ],
      0,
      6,
    )
  }
  post(
    'Ash',
    s * 261,
    223,
    [
      [89, 154],
      [211, 158],
      [473, 93],
      [820, 137],
      [1080, 72],
    ],
    8,
  )
  for (const i of [-1, 0, 1])
    post(
      'Lime',
      s * 259 + i * 86,
      354,
      [
        [84, 36],
        [136, 49],
        [209, 24],
      ],
      6,
    )
}
part('Spout')
slab('Ash', 0, 0, 576, 486, -315, 256, 75, 84)
slab('Lime', 0, -75, 422, 276, 144, 511, 42, 53)
slab('Shadow', 0, -111, 344, 51, 497, 536, 9)
for (const s of sides) {
  wire(
    'Lime',
    [
      [s * 136, 168, -47, 119],
      [s * 254, 298, -154, 76],
      [s * 324, 478, -251, 14],
    ],
    0,
    8,
  )
  wire(
    'Lime',
    [
      [s * 43, 87, 325, 45],
      [s * 176, 171, 266, 67],
      [s * 294, 190, 74, 37],
    ],
    0,
    7,
  )
  slab('Gold', s * 191, 89, 76, 46, 241, 298, 11, 15)
  post(
    'Shadow',
    s * 99,
    428,
    [
      [46, 43],
      [81, 31],
    ],
    7,
  )
}
part('Guard')
for (const s of sides) {
  post(
    'Lead',
    s * 142,
    0,
    [
      [0, 132],
      [174, 123],
      [527, 98],
      [651, 147],
      [1030, 125],
    ],
    8,
  )
  post(
    'Ash',
    s * 364,
    0,
    [
      [821, 91],
      [1070, 117],
      [1310, 87],
      [1510, 119],
      [1641, 101],
    ],
    9,
  )
  post(
    'Lead',
    s * 344,
    0,
    [
      [1413, 177],
      [1552, 196],
      [1661, 176],
      [1738, 99],
    ],
    10,
  )
}
post(
  'Ash',
  0,
  0,
  [
    [801, 377],
    [1095, 265],
    [1185, 289],
    [1411, 389],
    [1597, 339],
    [1728, 162],
  ],
  10,
)
post(
  'Lead',
  0,
  0,
  [
    [1665, 176],
    [1772, 217],
    [2000, 249],
    [2125, 171],
    [2182, 59],
  ],
  10,
)
for (let i = -3; i <= 3; i++) slab('Bronze', i * 45, 1888, 18, 153, 161, 255)
cut(
  'Wine',
  [
    [-551, 1334],
    [66, 1334],
    [43, 844],
    [-241, 539],
    [-536, 849],
  ],
  130,
  329,
  29,
)
star('Gold', -241, 1022, 196, 331)
post(
  'Oak',
  573,
  169,
  [
    [0, 32],
    [2341, 32],
  ],
  8,
)
cut(
  'Lime',
  [
    [540, 2062],
    [482, 2360],
    [573, 2684],
    [662, 2360],
    [606, 2062],
  ],
  138,
  210,
  14,
)

palette.Roof = ['#434455']
const ops = operations(palette)
for (const target of [
  'Cloud_Mist',
  'Limb_Bark',
  'Spike_Bark',
  'Root_Bark',
  'Grip_Bark',
  'Trunk_Bark',
])
  ops.push({ op: 'object.set', target: '$' + target, smooth: true })
export default ops
