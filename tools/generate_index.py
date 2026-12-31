#!/usr/bin/env python3
"""Generate the eowLabs ReaPack index.xml from package headers."""

from pathlib import Path
from urllib.parse import quote
import hashlib
import re
import xml.sax.saxutils as xml

ROOT = Path(__file__).resolve().parents[1]
TAG = "eowLabs-20261231"
TIME = "2026-12-31T12:00:00Z"
REPO = "eowaudio/eowLabs-ReaScripts"
CATEGORIES = [
    ("SessionPrep", "SessionPrep_eowLabs.lua"),
    ("CueStationQR", "CueStationQR_eowLabs.lua"),
    ("DeliverEase", "DeliverEase_eowLabs.lua"),
]


def sha256_prefixed(path: Path) -> str:
    return "1220" + hashlib.sha256(path.read_bytes()).hexdigest()


def source_url(rel: str) -> str:
    encoded = "/".join(quote(part) for part in rel.split("/"))
    return f"https://raw.githubusercontent.com/{REPO}/refs/tags/{TAG}/{encoded}"


def extract_comment(text: str) -> str:
    if text.startswith("--[["):
        return text.split("]]", 1)[0][4:]
    lines = []
    for line in text.splitlines():
        if not line.startswith("--"):
            break
        lines.append(line[2:].removeprefix(" "))
    return "\n".join(lines)


def extract_header(comment: str, tag: str) -> str:
    found = re.search(
        r"(?m)^@" + re.escape(tag) + r"(?:[ \t]+([^\n]*))?[ \t]*\n((?:[ \t]+[^\n]*\n?)*)",
        comment + "\n",
    )
    if not found:
        return ""
    value = ((found.group(1) or "") + "\n" + found.group(2)).strip()
    return "\n".join(line.strip() for line in value.splitlines() if line.strip())


def parse_provides(comment: str):
    block = extract_header(comment, "provides")
    items = []
    for line in block.splitlines():
        line = line.strip()
        if not line:
            continue
        opts = []
        if line.startswith("["):
            end = line.find("]")
            opts = line[1:end].split()
            line = line[end + 1 :].strip()
        src, _, dest = line.partition(" > ")
        src = src.strip()
        dest = dest.strip() or Path(src).name
        items.append((opts, src, dest))
    return items


def source_attrs(opts, dest, package_name, default_main=False):
    attrs = {}
    file_type = None
    main = None
    nomain = "nomain" in opts
    for opt in opts:
        if opt.startswith("main="):
            main = opt.split("=", 1)[1]
        elif opt in {
            "script",
            "effect",
            "webinterface",
            "data",
            "theme",
            "extension",
        }:
            file_type = opt
        elif opt == "main":
            main = "main"
    if file_type:
        attrs["type"] = file_type
    if dest != package_name:
        attrs["file"] = dest
    if main:
        attrs["main"] = main
    elif default_main and not nomain and not file_type:
        attrs["main"] = "main"
    return attrs


def format_attrs(attrs):
    order = ["main", "file", "type", "hash"]
    parts = []
    for key in order:
        if key in attrs:
            parts.append(f'{key}="{xml.escape(attrs[key])}"')
    for key, value in attrs.items():
        if key not in order:
            parts.append(f'{key}="{xml.escape(value)}"')
    return (" " + " ".join(parts)) if parts else ""


def main():
    lines = [
        '<?xml version="1.0" encoding="utf-8"?>',
        '<index version="1" name="eowLabs">',
    ]
    for category, filename in CATEGORIES:
        package_path = ROOT / category / filename
        text = package_path.read_text(encoding="utf-8")
        comment = extract_comment(text)
        version = extract_header(comment, "version")
        author = extract_header(comment, "author") or "eowLabs"
        desc = extract_header(comment, "description") or filename
        changelog = extract_header(comment, "changelog")
        lines.append(f'  <category name="{xml.escape(category)}">')
        lines.append(
            f'    <reapack name="{xml.escape(filename)}" type="script" desc="{xml.escape(desc)}">'
        )
        lines.append(
            f'      <version name="{xml.escape(version)}" author="{xml.escape(author)}" time="{TIME}">'
        )
        main_attrs = {
            "main": "main",
            "hash": sha256_prefixed(package_path),
        }
        rel = f"{category}/{filename}"
        lines.append(f"        <source{format_attrs(main_attrs)}>{xml.escape(source_url(rel))}</source>")
        for opts, src, dest in parse_provides(comment):
            provided = ROOT / category / src
            attrs = source_attrs(opts, dest, filename)
            attrs["hash"] = sha256_prefixed(provided)
            rel = f"{category}/{src}"
            lines.append(
                f"        <source{format_attrs(attrs)}>{xml.escape(source_url(rel))}</source>"
            )
        lines.append("        <changelog>" + xml.escape(changelog) + "</changelog>")
        lines.append("      </version>")
        lines.append("    </reapack>")
        lines.append("  </category>")
    lines.append("</index>")
    (ROOT / "index.xml").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Wrote index.xml for tag {TAG}")


if __name__ == "__main__":
    main()
