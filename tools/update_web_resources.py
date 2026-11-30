#!/usr/bin/env python3
"""Keep the formal Web export rooted in the game and its dynamic narration."""
from pathlib import Path
import json
import re

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "godot"


def resources():
    pending = ["scenes/main.tscn", "assets/branding/guan-seal-icon.png"]
    # These clips are addressed by JSON or constructed filenames at runtime.
    narration = json.loads((PROJECT / "data/prologue.json").read_text())
    pending.extend(scene["audio"].removeprefix("res://") for scene in narration["scenes"])
    pending.extend(f"assets/prologue/audio/{name}.wav" for name in ["wind", "paper", "seal", "wheels", "gate"])
    visited = set()
    while pending:
        relative = pending.pop()
        if relative in visited or relative.endswith("/"):
            continue
        path = PROJECT / relative
        if not path.is_file() or not path.resolve().is_relative_to(PROJECT):
            raise ValueError(f"Missing formal export dependency: {relative}")
        visited.add(relative)
        if path.suffix in {".gd", ".tscn", ".tres", ".gdshader", ".json"}:
            pending.extend(re.findall(r'res://([^"\s)]+)', path.read_text()))
    return sorted(visited)


def main():
    selected = resources()
    preset = PROJECT / "export_presets.cfg"
    text = preset.read_text()
    text = re.sub(r'^export_filter=.*$', 'export_filter="resources"', text, count=1, flags=re.M)
    text = re.sub(r'^export_files=.*\n', '', text, count=1, flags=re.M)
    line = "export_files=PackedStringArray(" + ", ".join(json.dumps("res://" + item) for item in selected) + ")\n"
    text = text.replace('export_filter="resources"\n', 'export_filter="resources"\n' + line, 1)
    excluded = re.search(r'^exclude_filter="(.*)"$', text, re.M)
    filters = [item for item in excluded[1].split(",") if not item.startswith(("assets/sishui-", "scenes/prototypes/sishui_", "scripts/sishui_"))]
    text = text[:excluded.start()] + 'exclude_filter="' + ",".join(filters) + '"' + text[excluded.end():]
    preset.write_text(text)
    print(f"Formal Web export: {len(selected)} explicit dependencies, including dynamic narration; source candidates and tests excluded.")


if __name__ == "__main__":
    main()
