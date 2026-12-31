"""Convert the two prepared playback streams without a DCC, pip or source artwork."""
from pathlib import Path
import json
import math
import struct


def smooth(a, b, x):
    t = max(0, min(1, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def fit_lips(u, v):
    # Keep this aligned with the existing HD face atlas correction in archive.gd.
    x, y = abs(u * 256 - 127.5), abs(v * 128 - 86)
    weight = (1 - smooth(21, 36, x)) * (1 - smooth(2, 13, y))
    return u, v + weight * (2.3 + 1.4 * smooth(8, 20, x)) / 128


def read_part(data, span):
    start, count = span
    if start < 0 or count <= 0 or start + count > len(data):
        raise ValueError("Invalid stage data range")
    return data[start:start + count]


def export(media, dest):
    dest.mkdir(parents=True, exist_ok=True)
    reference = None
    for edit, key in enumerate(("Harry", "HarryEdit")):
        src = (media / (key + ".stage")).read_bytes()
        base = 4 + struct.unpack_from("<I", src)[0]
        header = json.loads(src[4:base])
        data = memoryview(src)[base:]
        points, rows = header["size"]
        clips = header["clips"]
        if reference is None:
            reference = clips
        if (list(clips.items()) != list(reference.items()) or len(clips) != 11
                or points != (494, 18449)[edit] or rows != 1098 or len(header["parts"]) != 4):
            raise ValueError("Expected the matching Harry comparison pair")
        with (dest / (key + ".bin")).open("wb") as out:
            out.write(struct.pack("<4sIII", b"HPC1", points, rows // 3, len(clips)))
            for name, (first, count, seconds) in clips.items():
                if not (0 <= first < first + count <= rows // 3 and 0 < seconds < 60 and len(name) < 32):
                    raise ValueError(name)
                out.write(struct.pack("<32sIIf", name.encode("ascii"), first, count, seconds))
            # The viewer uses the first two RGBA16F planes. No simulated voice or jaw motion.
            motion = read_part(data, header["motion"])
            if len(motion) != points * rows * 8:
                raise ValueError("Bad animation length")
            out.write(motion[:points * (rows // 3) * 16])
            total = 0
            for index, part in enumerate(header["parts"]):
                if part["name"] != f"Harry{index}" or part["mask"] != (index == 3):
                    raise ValueError("Unexpected surface order")
                png = ((media / f"Harry{index}.hd.png").read_bytes() if edit and index != 3
                       else read_part(data, part["map"]))
                dims = struct.unpack_from(">II", png, 16)
                expected = (((256, 256), (256, 256), (256, 128), (128, 128)),
                            ((1254, 1254), (1254, 1254), (1774, 887), (128, 128)))
                if dims != expected[edit][index] or png[:8] != b"\x89PNG\r\n\x1a\n":
                    raise ValueError("Wrong paint map")
                uv = read_part(data, part["uv"])
                lookup = read_part(data, part["lookup"])
                if len(uv) != len(lookup) or len(uv) % 24:
                    raise ValueError("Bad triangle stream")
                total += len(uv) // 24
                out.write(struct.pack("<II", len(png), len(uv) // 8))
                out.write(png)
                for (point, code), (u, v) in zip(struct.iter_unpack("<ff", lookup), struct.iter_unpack("<ff", uv)):
                    if not (point.is_integer() and 0 <= point < points and 0 <= code <= 15
                            and math.isfinite(u) and math.isfinite(v)):
                        raise ValueError("Invalid corner")
                    kind = int(code // 2)
                    ao = code - 2 * kind if code else 1
                    rough = (.78, .85, .65, .43, .745, .65, .85, .61)[kind]
                    spec = (.19, .14, .145, .51, .175, .145, .14, .25)[kind]
                    if edit and index == 2:
                        u, v = fit_lips(u, v)
                    out.write(struct.pack("<IffBBBB", int(point), u, v, round(255 * ao / 1.1),
                                          round(255 * rough), round(255 * spec), 255))
            if total != (954, 36346)[edit]:
                raise ValueError("Unexpected triangle count")
        print(f"{key} verified, {total} triangles and {len(clips)} clips")
