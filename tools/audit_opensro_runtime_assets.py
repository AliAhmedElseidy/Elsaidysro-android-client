#!/usr/bin/env python3
"""Compare runtime catalog references with the pinned delivery inventory."""
import json
import struct
from pathlib import Path
from collections import Counter

ROOT = Path("/opt/opensro/repo/.generated/client-public/assets")

def main():
    manifest = json.loads(Path("opensro_asset_manifest.json").read_text())
    paths = {"/" + x["file"] for x in manifest["loose"]}
    for entry in manifest["packs"]:
        with (ROOT / "packs" / entry["file"]).open("rb") as f:
            header = f.read(12)
            assert header[:8] == b"SROPACK2"
            index = json.loads(f.read(struct.unpack("<I", header[8:])[0]))
            paths.update(x["path"] for x in index["files"])
    paths |= {x[:-3] for x in paths if x.endswith(".json.gz")}
    roster = json.loads((ROOT / "char/roster.json").read_text())
    npc = json.loads((ROOT / "npc/manifest.json").read_text())
    groups = {
        "characters": [x.get("glb", "") for x in roster["models"]],
        "equipment": [b.get("glb", "") for x in roster["dress"]["equipment"].values()
                      for b in (x.get("bodies") or {}).values() if b],
        "npc_resources": [x.get("glb", "") for x in npc["resources"].values()],
    }
    report = {}
    for name, refs in groups.items():
        refs = set(x for x in refs if x)
        report[name] = {"references":len(refs), "available":sum(x in paths for x in refs),
                        "missing":sorted(x for x in refs if x not in paths)}
    report["delivery"] = {"packs":len(manifest["packs"]), "loose_files":len(manifest["loose"]),
                         "bytes":manifest["total_bytes"], "virtual_paths":len(paths)}
    report["runtime_limits"] = [
        "Outdoor sectors with terrain and outdoor object resources are supported.",
        "Dungeon scenery is rendered; collision, portals, and special scene formats remain incomplete.",
        "Raw effects, animation and audio files remain available through the asset store; full gameplay integration is incomplete.",
        "The JOBSRO source tree does not contain a complete original runtime pack inventory."
    ]
    out = Path("data/opensro/runtime_compatibility.json")
    out.write_text(json.dumps(report, indent=2) + "\n")
    for name in groups:
        print(name, report[name]["available"], "/", report[name]["references"])

if __name__ == "__main__":
    main()
