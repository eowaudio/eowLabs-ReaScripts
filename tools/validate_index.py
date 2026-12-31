from pathlib import Path
from urllib.parse import unquote, urlsplit
import hashlib
import re
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
index = ET.parse(root / "index.xml").getroot()
EXPECTED_CATEGORIES = ["eowLABS/SessionPrep", "eowLABS/CueStationQR", "eowLABS/DeliverEase"]
REPO_FOLDERS = {
    "eowLABS/SessionPrep": "SessionPrep",
    "eowLABS/CueStationQR": "CueStationQR",
    "eowLABS/DeliverEase": "DeliverEase",
}
EXPECTED_PACKAGES = 3
CURRENT_TAG = "eowLabs-20261231.1"


def require(condition, message):
    if not condition:
        raise SystemExit("Validation failed: " + message)


def tidy(text):
    return "\n".join(line.strip() for line in (text or "").strip().splitlines() if line.strip())


def extract_header(text, tag):
    # The commented ReaScript metadata block may use --[[ or individual -- lines.
    if text.startswith("--[["):
        comment = text.split("]]", 1)[0][4:]
    else:
        lines = []
        for line in text.splitlines():
            if not line.startswith("--"):
                break
            lines.append(line[2:].removeprefix(" "))
        comment = "\n".join(lines)
    found = re.search(
        r"(?m)^@" + re.escape(tag) + r"(?:[ \t]+([^\n]*))?[ \t]*\n((?:[ \t]+[^\n]*\n?)*)",
        comment + "\n",
    )
    if not found:
        return ""
    return tidy((found.group(1) or "") + "\n" + found.group(2))


def release_notes(text, version):
    heading = re.search(r"(?m)^## " + re.escape(version) + r"\s+—\s+\d{4}-\d{2}-\d{2}\s*$", text)
    if not heading:
        return ""
    section = re.split(r"(?m)^## ", text[heading.end() :], maxsplit=1)[0]
    return tidy(section)


require(index.tag == "index" and index.attrib.get("version") == "1", "invalid index root")
require(index.attrib.get("name") == "eowLabs", "unexpected repository name")
categories = index.findall("category")
require([c.attrib["name"] for c in categories] == EXPECTED_CATEGORIES, "unexpected category names")
total_versions = total_sources = matched_current = 0
current_owners = set()
for cat in categories:
    category = cat.attrib["name"]
    repo_folder = REPO_FOLDERS[category]
    for package in cat.findall("reapack"):
        name = package.attrib["name"]
        main = root / repo_folder / name
        text = main.read_text(encoding="utf-8")
        current = extract_header(text, "version")
        header_notes = extract_header(text, "changelog")
        docs = (root / "Documentation" / repo_folder / "CHANGELOG.md").read_text(encoding="utf-8")
        versions = package.findall("version")
        require(bool(versions), f"{category}: no versions")
        matches = [v for v in versions if v.attrib["name"] == current]
        require(len(matches) == 1, f"{category}: script version not uniquely represented")
        for version in versions:
            number = version.attrib["name"]
            total_versions += 1
            log = tidy(version.findtext("changelog"))
            require(bool(log), f"{category} {number}: missing ReaPack changelog")
            require(log == release_notes(docs, number), f"{category} {number}: XML and Markdown changelogs differ")
            if number == current:
                require(log == header_notes, f"{category} {number}: Lua changelog metadata differs")
                matched_current += 1
            seen = set()
            sources = version.findall("source")
            require(bool(sources), f"{category} {number}: no install sources")
            for source in sources:
                total_sources += 1
                url = urlsplit(source.text or "")
                prefix = "/eowaudio/eowLabs-ReaScripts/refs/tags/"
                require(
                    url.scheme == "https"
                    and url.netloc == "raw.githubusercontent.com"
                    and url.path.startswith(prefix),
                    f"{category} {number}: expected tagged GitHub download",
                )
                path_parts = unquote(url.path[len(prefix) :]).split("/", 1)
                require(len(path_parts) == 2 and bool(path_parts[0]), "source lacks release tag or file")
                tag, rel = path_parts
                path = Path(rel)
                require(
                    not path.is_absolute() and ".." not in path.parts and path.parts[0] == repo_folder,
                    f"{category}: invalid source path",
                )
                checksum = source.attrib.get("hash", "")
                require(bool(re.fullmatch("1220[0-9a-f]{64}", checksum)), f"{category} {number}: missing or invalid SHA-256")
                if number == current:
                    require(tag == CURRENT_TAG, f"{category} {number}: current sources must use {CURRENT_TAG}")
                    require(
                        checksum == "1220" + hashlib.sha256((root / path).read_bytes()).hexdigest(),
                        f"{category} {number}: checksum mismatch {path}",
                    )
                    filetype = source.attrib.get("type", package.attrib["type"])
                    filename = source.attrib.get("file", name)
                    target = (filetype, category if filetype in ("script", "effect") else "", filename)
                    require(target not in current_owners, f"duplicate install target {target}")
                    current_owners.add(target)
                    require((root / path).is_file(), f"{category} {number}: missing file {path}")
                key = (
                    source.attrib.get("type", package.attrib["type"]),
                    source.attrib.get("file", name),
                    source.attrib.get("platform", "all"),
                )
                require(key not in seen, f"{category} {number}: duplicate version source {key}")
                seen.add(key)
require(matched_current == EXPECTED_PACKAGES, f"expected {EXPECTED_PACKAGES} current utility releases")
print(
    f"Verified {matched_current} current packages, {total_versions} version changelogs, {total_sources} source declarations, source checksums and install targets."
)
