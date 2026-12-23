#!/usr/bin/env python3
"""Render bundled BGM MIDIs once with FluidR3 GM to loopable Ogg Vorbis.

PHIA itself never plays MIDI.  The rendered files are placed in
dist/bgm_ogg and the packaging step substitutes them for sound/bgm/*.mid.
The release/reverb tail after the exact MIDI loop length is mixed back
into the beginning, so AudioStreamOggVorbis looping has no gap or click
from a truncated tail.
"""
import array
import concurrent.futures
import hashlib
import json
import os
import struct
import subprocess
import sys
import wave
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WORKSPACE = ROOT.parent
SOURCE_ZIP = WORKSPACE / "your_files/PHIA-Linux.zip"
SF2 = ROOT / "assets/FluidR3_GM.sf2"
OUT = ROOT / "dist/bgm_ogg"
TMP = Path("/tmp/phia_bgm_render")
FLUIDSYNTH = Path(os.environ.get(
    "FLUIDSYNTH", "/tmp/fluidsynth-debs/root/usr/bin/fluidsynth"))
ENV = dict(os.environ)
ENV["LD_LIBRARY_PATH"] = "/tmp/fluidsynth-debs/root/usr/lib/x86_64-linux-gnu"


def vlq(data, i):
    value = 0
    while True:
        byte = data[i]
        i += 1
        value = (value << 7) | (byte & 0x7F)
        if byte < 0x80:
            return value, i


def midi_duration(data):
    if data[:4] != b"MThd":
        raise ValueError("not a MIDI file")
    _fmt, tracks, division = struct.unpack(">HHH", data[8:14])
    if division & 0x8000:
        raise ValueError("SMPTE division is not supported")
    i = 14
    tempos = [(0, 500000)]
    max_tick = 0
    for _ in range(tracks):
        if data[i:i + 4] != b"MTrk":
            raise ValueError("missing MTrk")
        length = struct.unpack(">I", data[i + 4:i + 8])[0]
        i += 8
        end = i + length
        tick = 0
        status = 0
        while i < end:
            delta, i = vlq(data, i)
            tick += delta
            if data[i] >= 0x80:
                status = data[i]
                i += 1
            if status == 0xFF:
                typ = data[i]
                i += 1
                size, i = vlq(data, i)
                if typ == 0x51 and size == 3:
                    tempos.append((tick, int.from_bytes(data[i:i + 3], "big")))
                i += size
            elif status in (0xF0, 0xF7):
                size, i = vlq(data, i)
                i += size
            else:
                i += 1 if status >> 4 in (0xC, 0xD) else 2
            max_tick = max(max_tick, tick)
        i = end
    seconds = 0.0
    last_tick = 0
    tempo = 500000
    for tick, next_tempo in sorted(dict(tempos).items()) + [(max_tick, tempo)]:
        seconds += (tick - last_tick) * tempo / division / 1_000_000
        last_tick = tick
        tempo = next_tempo
    return seconds


def wrap_tail(wav_path, loop_seconds):
    with wave.open(str(wav_path), "rb") as src:
        params = src.getparams()
        frames = src.readframes(src.getnframes())
    if params.sampwidth != 2 or params.nchannels != 2:
        raise ValueError(f"unexpected WAV format {params}")
    samples = array.array("h")
    samples.frombytes(frames)
    loop_frames = max(1, round(loop_seconds * params.framerate))
    loop_samples = loop_frames * 2
    if len(samples) < loop_samples:
        samples.extend([0] * (loop_samples - len(samples)))
    body = array.array("i", samples[:loop_samples])
    # Fold every tail sample back into the loop.  Short loops (the
    # 0.75-second default.mid) therefore wrap more than once.
    for index, value in enumerate(samples[loop_samples:]):
        body[index % loop_samples] += value
    peak = max((abs(v) for v in body), default=0)
    if peak > 32767:
        scale = 32767 / peak
        body = array.array("i", (round(v * scale) for v in body))
        peak = 32767
    wrapped = wav_path.with_suffix(".loop.wav")
    with wave.open(str(wrapped), "wb") as dst:
        dst.setparams(params._replace(nframes=loop_frames))
        dst.writeframes(array.array("h", body).tobytes())
    return wrapped, loop_frames / params.framerate, peak / 32768.0


def render_one(item):
    name, data = item
    stem = Path(name).stem
    midi_path = TMP / (stem + ".mid")
    wav_path = TMP / (stem + ".wav")
    ogg_path = OUT / (stem + ".ogg")
    midi_path.write_bytes(data)
    duration = midi_duration(data)
    if ogg_path.exists() and ogg_path.stat().st_size > 0:
        # Resume an interrupted render; peak is not re-measured.
        return {"source": name, "ogg": ogg_path.name,
                "midi_seconds": round(duration, 6),
                "loop_seconds": round(duration, 6), "peak": 0,
                "bytes": ogg_path.stat().st_size,
                "sha256": hashlib.sha256(ogg_path.read_bytes()).hexdigest()}
    subprocess.run(
        [str(FLUIDSYNTH), "-ni", "-F", str(wav_path), "-r", "44100",
         "-g", "0.5", str(SF2), str(midi_path)],
        check=True, env=ENV, stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL)
    loop_wav, loop_seconds, peak = wrap_tail(wav_path, duration)
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-i", str(loop_wav),
         "-ar", "44100", "-c:a", "libvorbis", "-q:a", "5",
         str(ogg_path)], check=True)
    wav_path.unlink(missing_ok=True)
    loop_wav.unlink(missing_ok=True)
    midi_path.unlink(missing_ok=True)
    return {
        "source": name,
        "ogg": ogg_path.name,
        "midi_seconds": round(duration, 6),
        "loop_seconds": round(loop_seconds, 6),
        "peak": round(peak, 6),
        "bytes": ogg_path.stat().st_size,
        "sha256": hashlib.sha256(ogg_path.read_bytes()).hexdigest(),
    }


def main():
    if not FLUIDSYNTH.exists():
        raise SystemExit(f"fluidsynth not found: {FLUIDSYNTH}")
    OUT.mkdir(parents=True, exist_ok=True)
    TMP.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(SOURCE_ZIP) as archive:
        items = [(info.filename, archive.read(info.filename))
                 for info in archive.infolist()
                 if info.filename.lower().startswith("sound/bgm/")
                 and info.filename.lower().endswith((".mid", ".midi"))]
    print(f"rendering {len(items)} BGM files", flush=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        rows = list(pool.map(render_one, items))
    rows.sort(key=lambda row: row["source"].lower())
    manifest = {
        "renderer": "FluidSynth 2.3.4",
        "soundfont": "FluidR3_GM.sf2",
        "format": "Ogg Vorbis q5, 44100 Hz stereo",
        "loop": "exact MIDI duration; release/reverb tail folded into head",
        "count": len(rows),
        "total_seconds": round(sum(r["loop_seconds"] for r in rows), 3),
        "total_bytes": sum(r["bytes"] for r in rows),
        "tracks": rows,
    }
    (OUT / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8")
    print(json.dumps({k: manifest[k] for k in
                      ("count", "total_seconds", "total_bytes")}, indent=2))


if __name__ == "__main__":
    main()
