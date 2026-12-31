#!/usr/bin/env python3
"""Build the pinned mobile delivery manifest from the existing OpenSRO packs."""
import argparse
import collections
import hashlib
import json
import struct
from pathlib import Path

BASE = "https://sro.elsaidy.org/assets/packs/"

def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", type=Path, default=Path("/opt/opensro/repo/.generated/client-public/assets"))
    ap.add_argument("--output", type=Path, default=Path("data/opensro"))
    ap.add_argument("--manifest", type=Path, default=Path("opensro_asset_manifest.json"))
    args = ap.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    packs, paths = [], set()
    for p in sorted((args.source / "packs").glob("*.bin")):
        with p.open("rb") as f:
            head = f.read(12)
            assert head[:8] == b"SROPACK2", p
            n = struct.unpack("<I", head[8:])[0]
            index = json.loads(f.read(n))
            assert index["format"] == "sro-asset-pack" and index["version"] == 2
            start = 12 + n
            for row in index["files"]:
                name = row["path"]
                assert name.startswith("/assets/") and ".." not in name
                assert name not in paths, name
                paths.add(name)
                size = row.get("stored", {}).get("length", row["length"])
                assert 0 <= row["offset"] and start + row["offset"] + size <= p.stat().st_size
        packs.append({"file": p.name, "size": p.stat().st_size, "sha256": digest(p),
                      "entries": len(index["files"])})
    source = json.loads((args.source / "manifest.json").read_text())["files"]
    aliases = paths | {p.removesuffix(".gz") for p in paths if p.endswith(".json.gz")}
    missing = [row["path"] for row in source if "/" + row["path"] not in aliases
               and not row["path"].startswith("assets/packs/")]
    source_by_path = {row["path"]: row for row in source}
    loose = [{"file": name, "size": source_by_path[name]["size"],
              "sha256": source_by_path[name]["sha256"]} for name in missing]
    for row in loose:
        path = args.source.parent / row["file"]
        assert path.stat().st_size == row["size"] and digest(path) == row["sha256"], path
    manifest = {"format": "opensro-android-assets", "version": "v1.150-p35-1",
                "protocol": 35, "base": BASE, "packs": packs,
                "loose": loose, "origin": "https://sro.elsaidy.org/",
                "total_bytes": sum(p["size"] for p in packs + loose)}
    args.manifest.write_text(json.dumps(manifest, separators=(",", ":")) + "\n")
    report = {"source_manifest_files": len(source), "packed_entries": len(paths),
              "packs": len(packs), "unmatched_source_paths": missing,
              "note": "JSON gzip aliases and pack containers are accounted for; unmatched paths require review."}
    (args.output / "inventory_comparison.json").write_text(json.dumps(report, indent=2) + "\n")
    print("Packs", len(packs), "entries", len(paths), "unmatched", len(missing))

if __name__ == "__main__":
    main()
