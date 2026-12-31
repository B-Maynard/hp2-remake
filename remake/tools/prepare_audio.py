"""Prepare an external audio library from a verified PC installation (package v79)."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import struct
import tempfile
import wave

import av


def compact(data, pos):
    """Read a signed, variable-width package index."""
    first = data[pos]
    value = first & 63
    pos += 1
    if first & 64:
        for shift in (6, 13, 20, 27):
            byte = data[pos]
            value |= (byte & 127) << shift
            pos += 1
            if byte < 128:
                break
        else:
            raise ValueError("Invalid package index")
    return (-value if first & 128 else value), pos


def sounds(path):
    data = path.read_bytes()
    magic, version, _, count, pos, exports, table = struct.unpack_from("<7I", data)
    if (magic, version) != (0x9E2A83C1, 79):
        raise ValueError(f"Unsupported package {path.name}")
    names = []
    for _ in range(count):
        length, pos = compact(data, pos)
        if length <= 0 or data[pos + length - 1]:
            raise ValueError("Invalid package name")
        names.append(data[pos:pos + length - 1].decode("cp1252").lower())
        pos += length + 4

    pos = table
    for _ in range(exports):
        _, pos = compact(data, pos)
        _, pos = compact(data, pos)
        name, pos = compact(data, pos + 4)
        length, pos = compact(data, pos + 4)
        if not length:
            continue
        offset, pos = compact(data, pos)
        if min(name, length, offset) < 0 or offset + length > len(data):
            raise ValueError("Invalid export bounds")
        obj = data[offset:offset + length]
        # Exclude group and script exports. Both sound encodings have a
        # 30-byte header followed by the payload size, data and optional lip data.
        if obj[:2] not in (b"\0\1", b"\0\2"):
            continue
        key = names[name]
        if not re.fullmatch(r"[a-z0-9_&-]+", key):
            raise ValueError("Invalid audio key")
        size, start = compact(obj, 30)
        if size <= 0 or start + size > length:
            raise ValueError(f"Truncated audio for {key}")
        yield key, obj[:30], obj[start:start + size]


def write_clip(path, header, payload):
    if header[1] == 2:
        with wave.open(io.BytesIO(payload)) as sound:
            if sound.getnchannels() != 1 or sound.getsampwidth() != 2:
                raise ValueError("Expected 16-bit mono WAV")
            rate = sound.getframerate()
            samples = sound.getnframes()
            pcm = sound.readframes(samples)
    else:
        samples, bits, channels, rate = struct.unpack_from("<4I", header, 10)
        if (bits, channels) != (16, 1) or len(payload) != (samples + 27) // 28 * 15:
            raise ValueError(f"Unexpected XA format in {path.name}")
        # Supply a Maxis XA container to FFmpeg so it splits 15-byte blocks
        # and carries predictor history across them. Drop final block padding.
        prefix = struct.pack("<4sIHHIIHH", b"XAI\0", samples * 2, 1, 1, rate, rate * 2, 2, 16)
        with av.open(io.BytesIO(prefix + payload), format="xa") as container:
            pcm = b"".join(bytes(frame.planes[0])[:frame.samples * 2]
                           for frame in container.decode(audio=0))[:samples * 2]
    if not samples or len(pcm) != samples * 2 or rate not in (22050, 44100):
        raise ValueError(f"Invalid PCM in {path.name}")
    with wave.open(str(path), "wb") as out:
        out.setparams((1, 2, rate, samples, "NONE", ""))
        out.writeframes(pcm)
    return samples / rate


def copy_music(track, target):
    # Some discs have malformed Vorbis comments. Remux without re-encoding
    # and verify that each compressed audio packet survived unchanged.
    with av.open(str(track)) as source, av.open(str(target), "w") as output:
        original = source.streams.audio[0]
        if original.codec_context.name != "vorbis":
            raise ValueError(f"Unsupported music format {track.name}")
        stream = output.add_stream_from_template(original)
        expected = []
        for packet in source.demux(audio=0):
            if packet.size:
                expected.append(hashlib.sha256(packet).digest())
                packet.stream = stream
                output.mux(packet)
    with av.open(str(target)) as result:
        if not expected or expected != [hashlib.sha256(p).digest() for p in result.demux(audio=0) if p.size]:
            raise ValueError(f"Music packet mismatch in {track.name}")


def prepare(root, dest, languages):
    index = {"version": 1, "music": {}, "effects": {}, "voices": {}}
    (dest / "music").mkdir()
    for track in sorted((root / "Music").glob("*.ogg")):
        copy_music(track, dest / "music" / track.name)
        index["music"][track.stem.lower()] = track.name
    print("music", len(index["music"]), flush=True)

    for lang, package, script in [("effects", root / "System/HPSounds.u", None), *languages]:
        (dest / lang).mkdir()
        text = {}
        if script:
            for line in script.read_text(encoding="cp1252").splitlines():
                key, sep, value = line.partition("=")
                if sep:
                    text[key.lower()] = re.sub(r"^\[[^]]*\]", "", value)
        clips = {}
        for key, header, payload in sounds(package):
            # Different package groups can share a short name.
            if key in clips:
                key += "_" + hashlib.sha256(payload).hexdigest()[:12]
            duration = write_clip(dest / lang / (key + ".wav"), header, payload)
            clips[key] = {"duration": duration}
            if key in text:
                clips[key]["text"] = text[key]
        if script:
            index["voices"][lang] = clips
        else:
            index["effects"] = clips
        print(lang, len(clips), flush=True)
    (dest / "library.json").write_text(json.dumps(index, ensure_ascii=False), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--french", type=Path, help="Local HpDialog.fre")
    parser.add_argument("--spanish", type=Path, help="Local HpDialog.spa")
    args = parser.parse_args()
    root, output = args.root.resolve(), args.output.resolve()
    if output.exists() or output.is_relative_to(Path(__file__).resolve().parents[2]) or output.is_relative_to(root):
        parser.error("Choose a new output directory outside the repository and retail root")
    languages = []
    for lang, code, script in (("en", "USA", root / "System/HpDialog.usa"),
                               ("fr", "FRE", args.french), ("es", "SPA", args.spanish)):
        if script:
            languages.append((lang, root / f"Sounds/AllDialog.{code}_uax", script))
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        stage = Path(temp) / "audio"
        stage.mkdir(mode=0o700)
        prepare(root, stage, languages)
        stage.rename(output)


if __name__ == "__main__":
    main()
