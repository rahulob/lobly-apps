"""Check every app, put its icon and shared code in it, and write catalog.json, the
list that Lobly OS downloads.

Run from the repository's root after changing an app:

    python3 tools/make_catalog.py
"""

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read_icon(app_id):
    """The picture in icons/<id>.txt as 24 rows of 6 hex digits."""
    rows = (ROOT / "icons" / f"{app_id}.txt").read_text(encoding="utf-8").split()
    if len(rows) != 24 or any(not re.fullmatch(r"[#.]{24}", row) for row in rows):
        raise ValueError(f"icons/{app_id}.txt: needs 24 lines of 24 characters, # or .")
    return "".join(f"{int(row.replace('#', '1').replace('.', '0'), 2):06x}" for row in rows)


def share_code(folder):
    """Copy shared/*.lua between its two marks, because an app is a single file."""
    path = folder / "main.lua"
    text = re.sub(
        r"(--\[\[ (shared/\w+\.lua) \]\]\n).*?(--\[\[ end \]\]\n)",
        lambda m: m[1] + (ROOT / m[2]).read_text(encoding="utf-8") + m[3],
        path.read_text(encoding="utf-8"),
        flags=re.S,
    )
    path.write_text(text, encoding="utf-8")


def read_app(folder):
    share_code(folder)
    if not re.fullmatch(r"[a-z0-9_-]{1,32}", folder.name):
        raise ValueError(f"{folder.name}: use lowercase letters, digits, - and _")
    manifest = json.loads((folder / "app.json").read_text(encoding="utf-8"))
    if not manifest.get("name") or not isinstance(manifest.get("api"), int):
        raise ValueError(f"{folder.name}/app.json: needs a name and an api number")
    if not re.fullmatch(r"\d+\.\d+\.\d+", manifest.get("version", "")):
        raise ValueError(f"{folder.name}/app.json: version must look like 1.0.0")
    if manifest.get("type") not in ("app", "game"):
        raise ValueError(f"{folder.name}/app.json: type must be app or game")
    if (folder / "main.lua").stat().st_size > 128 * 1024:
        raise ValueError(f"{folder.name}/main.lua: at most 128 KB")
    manifest["icon"] = read_icon(folder.name)
    text = json.dumps(manifest, indent=2, ensure_ascii=False) + "\n"
    (folder / "app.json").write_text(text, encoding="utf-8")
    files = sorted(p.name for p in folder.iterdir() if p.is_file() and not p.name.startswith("."))
    return {
        "id": folder.name,
        "name": manifest["name"],
        "version": manifest["version"],
        "description": manifest.get("description", ""),
        "type": manifest["type"],
        "api": manifest["api"],
        "icon": manifest["icon"],
        "files": files,
    }


apps = [read_app(p.parent) for p in sorted(ROOT.glob("*/app.json"))]
apps.sort(key=lambda app: app["name"].lower())
(ROOT / "catalog.json").write_text(json.dumps({"apps": apps}, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
print(f"catalog.json lists {len(apps)} apps")
