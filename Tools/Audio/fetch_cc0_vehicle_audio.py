#!/usr/bin/env python3
"""Fetch small CC0 vehicle recordings from the Openverse public API."""
import json
import os
import subprocess
import time
import urllib.parse
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "Assets", "Audio")
os.makedirs(OUT, exist_ok=True)

SAMPLES = [
    ("vehicle_engine_cc0", ["car engine idle recording", "car engine idling", "vehicle engine running"], 6.0, 90.0),
    ("vehicle_gear_shift_cc0", ["car gear shift transmission", "gear shift sound", "manual car changing gears"], 0.2, 12.0),
    ("vehicle_exhaust_cc0", ["car exhaust engine revving", "car exhaust accelerating", "motorcycle exhaust rev"], 2.0, 35.0),
]


def request_json(url):
    request = urllib.request.Request(url, headers={"User-Agent": "DhakaVelocityGameAssetBuilder/1.0"})
    with urllib.request.urlopen(request, timeout=35) as response:
        return json.loads(response.read().decode("utf-8"))


def choose_result(results, minimum, maximum):
    eligible = []
    for item in results:
        if str(item.get("license", "")).lower() != "cc0":
            continue
        duration = float(item.get("duration") or 0.0)
        if duration and not (minimum <= duration <= maximum):
            continue
        media_url = item.get("url")
        if not media_url or not str(media_url).startswith("https://"):
            continue
        filetype = str(item.get("filetype") or "").lower()
        if filetype not in ("mp3", "wav", "ogg"):
            continue
        eligible.append(item)
    eligible.sort(key=lambda item: (float(item.get("duration") or 0.0), str(item.get("title", ""))))
    return eligible[0] if eligible else None


def download_sample(filename, queries, minimum, maximum):
    chosen = None
    query_used = ""
    for query in queries:
        params = urllib.parse.urlencode({"q": query, "license": "cc0", "page_size": 30, "mature": "false"})
        api_url = "https://api.openverse.org/v1/audio/?" + params
        payload = request_json(api_url)
        chosen = choose_result(payload.get("results", []), minimum, maximum)
        if chosen is not None:
            query_used = query
            break
    if chosen is None:
        raise RuntimeError("No suitable CC0 recording found for queries: " + "; ".join(queries))
    extension = str(chosen.get("filetype", "mp3")).lower()
    source_path = os.path.join(OUT, filename + "_source." + extension)
    target = os.path.join(OUT, filename + ".ogg")
    request = urllib.request.Request(chosen["url"], headers={"User-Agent": "DhakaVelocityGameAssetBuilder/1.0"})
    with urllib.request.urlopen(request, timeout=60) as response:
        data = response.read(8_000_001)
        if len(data) > 8_000_000:
            raise RuntimeError("Audio sample exceeds 8 MB mobile asset limit: " + chosen.get("title", query_used))
        content_type = response.headers.get("Content-Type", "")
        audio_signature_ok = data.startswith((b"RIFF", b"OggS", b"ID3", b"\xff\xfb", b"\xff\xf3", b"\xff\xf2"))
        if not content_type.startswith("audio/") and not audio_signature_ok:
            raise RuntimeError("Openverse media URL did not return an audio file: " + content_type)
    with open(source_path, "wb") as output:
        output.write(data)
    conversion = subprocess.run(["ffmpeg", "-y", "-i", source_path, "-c:a", "libvorbis", "-q:a", "5", target], capture_output=True, text=True)
    if conversion.returncode != 0 or not os.path.exists(target):
        raise RuntimeError("Could not convert CC0 recording to Ogg Vorbis: " + conversion.stderr[-1000:])
    os.remove(source_path)
    if os.path.getsize(target) > 8_000_000:
        raise RuntimeError("Converted audio sample exceeds 8 MB mobile asset limit: " + chosen.get("title", query_used))
    return {
        "file": os.path.basename(target),
        "title": chosen.get("title", ""),
        "creator": chosen.get("creator", ""),
        "license": chosen.get("license", ""),
        "license_url": chosen.get("license_url", ""),
        "source_page": chosen.get("foreign_landing_url", ""),
        "duration_seconds": chosen.get("duration", 0),
        "file_size_bytes": os.path.getsize(target),
    }


def main():
    manifest = {"source": "Openverse public API", "license_policy": "CC0 only", "samples": []}
    for filename, queries, minimum, maximum in SAMPLES:
        manifest["samples"].append(download_sample(filename, queries, minimum, maximum))
        time.sleep(1.0)
    with open(os.path.join(OUT, "vehicle_audio_licenses.json"), "w", encoding="utf-8") as output:
        json.dump(manifest, output, indent=2, ensure_ascii=False)
    print("CC0_VEHICLE_AUDIO_COMPLETE", json.dumps(manifest, ensure_ascii=False))


if __name__ == "__main__":
    main()
