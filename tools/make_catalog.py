"""Check every app and write catalog.json, the list that Lobly OS downloads.

Run from the repository's root after changing an app:

    python3 tools/make_catalog.py
"""

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read_app(folder):
    if not re.fullmatch(r"[a-z0-9_-]{1,32}", folder.name):
        raise ValueError(f"{folder.name}: use lowercase letters, digits, - and _")
    manifest = json.loads((folder / "app.json").read_text(encoding="utf-8"))
    if not manifest.get("name") or not isinstance(manifest.get("api"), int):
        raise ValueError(f"{folder.name}/app.json: needs a name and an api number")
    if not re.fullmatch(r"\d+\.\d+\.\d+", manifest.get("version", "")):
        raise ValueError(f"{folder.name}/app.json: version must look like 1.0.0")
    if (folder / "main.lua").stat().st_size > 128 * 1024:
        raise ValueError(f"{folder.name}/main.lua: at most 128 KB")
    files = sorted(p.name for p in folder.iterdir() if p.is_file() and not p.name.startswith("."))
    return {
        "id": folder.name,
        "name": manifest["name"],
        "version": manifest["version"],
        "description": manifest.get("description", ""),
        "api": manifest["api"],
        "files": files,
    }


apps = [read_app(p.parent) for p in sorted(ROOT.glob("*/app.json"))]
apps.sort(key=lambda app: app["name"].lower())
(ROOT / "catalog.json").write_text(json.dumps({"apps": apps}, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
print(f"catalog.json lists {len(apps)} apps")
