"""Pack the edited v9 streams for a private playtest. Requires numpy and zstd.

Other spans keep their offsets relative to the uncompressed motion block.
Write only to a new staging directory, never back into the source library.
"""
import argparse
import json
from pathlib import Path
import struct
import subprocess

import numpy as np


def encode(source):
    with source.open("rb") as stream:
        size, = struct.unpack("<I", stream.read(4))
        desc = json.loads(stream.read(size))
        width, rows = desc["size"]
        if ("motion_delta_v1" in desc or desc["motion"] != [0, rows * width * 8]
                or rows % 3 or not 0 < width * rows <= 8192 ** 2):
            raise ValueError(f"Expected an unpacked v9 stage in {source.name}")
        planes = np.frombuffer(stream.read(rows * width * 8), "<u2").reshape(3, -1, width, 4)
        if np.any(planes[..., 3]):
            raise ValueError(f"Reserved alpha lane in use in {source.name}")
        # Delta encode each component modulo 65536 without rounding half floats.
        delta = planes.copy()
        delta[:, 1:] = planes[:, 1:] - planes[:, :-1]
        lanes = delta.view("u1").transpose(0, 3, 1, 2).tobytes()
        packed = subprocess.run(
            ["zstd", "-14", "-T1", "-cq"], input=lanes, stdout=subprocess.PIPE, check=True
        ).stdout
        desc["motion_delta_v1"] = len(packed)
        header = json.dumps(desc, separators=(",", ":")).encode()
        return struct.pack("<I", len(header)) + header + packed + stream.read()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    actors = sorted(args.source.glob("*Edit.stage"))
    if not actors or not (args.source / "HarryEdit.stage").is_file():
        parser.error("Missing animated Harry in source library")
    args.destination.mkdir(parents=True, exist_ok=False)
    for actor in actors:
        (args.destination / actor.name).write_bytes(encode(actor))


if __name__ == "__main__":
    main()
