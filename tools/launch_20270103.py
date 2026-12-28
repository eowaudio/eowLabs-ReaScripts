"""One-time, date-gated public launch of the approved eowLabs release.

Manual workflow dispatch is read-only; scheduled runs alone may publish.
The repository-specific token is supplied solely through a GitHub Actions secret.
"""
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET
from datetime import datetime, timezone

REPO = "eowaudio/eowLabs-ReaScripts"
TAG = "eowLabs-20270103"
COMMIT = "5a8302c75dee78c3c9cffc949bb2d1d40a8d6287"
RELEASE_ID = 500448076
INDEX_DIGEST = "b50ffaf6c0263d1a0777f6cef866d05e9c2afdf7aaae99919d4b6af64b1842b6"
ASSETS = {
    "CueStationQR_eowLabs_v1.0.0.zip": (849525, "8da460a0a122cc09c725ea564cdc3262d3ae49e67f15ec5ae82c476b28772034"),
    "SessionPrep_eowLabs_v1.2.0.zip": (575015, "19e574823ba1208dc71972b3d7d475c023f0a81e47e5f35afa8b50a1fcc31ed7"),
}
# Only these explicitly approved changes may differ from the immutable release tag.
# Pin the workflow and both funding-related blobs; the verifier itself is the
# only entry without a self-referential blob hash.
APPROVED_CHANGES = {
    ".github/workflows/launch-20270103.yml": ("added", "dbbd9fc6e97b69fc11ab26dcaad12675df34c73f"),
    "tools/launch_20270103.py": ("added", None),
    ".github/FUNDING.yml": ("added", "7d9768ed11e033f116d32fbfe849f9aa980b96a8"),
    "README.md": ("modified", "caaaaeec6a189c161ae321ac0f90bd3a7ab9eb53"),
}
START = datetime(2027, 1, 3, 5, 0, tzinfo=timezone.utc)
END = datetime(2027, 1, 3, 7, 0, tzinfo=timezone.utc)
BASE = f"https://api.github.com/repos/{REPO}"
RAW = f"https://raw.githubusercontent.com/{REPO}/"
DOWNLOAD = f"https://github.com/{REPO}/releases/download/{TAG}/"


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def fetch(url, token=None, method="GET", body=None, limit=10_000_000):
    headers = {"User-Agent": "eowLabs-release-verifier", "Accept": "application/vnd.github+json"}
    if token:
        # Never attach credentials to a raw-content or download request.
        require(url.startswith(BASE + "/") or url == BASE, "Authenticated URL is outside the approved repository API")
        headers["Authorization"] = f"Bearer {token}"
    if body is not None:
        headers["Content-Type"] = "application/json"
        body = json.dumps(body).encode()
    request = urllib.request.Request(url, headers=headers, data=body, method=method)
    with urllib.request.urlopen(request, timeout=25) as response:
        content = response.read(limit + 1)
        require(len(content) <= limit, "Response exceeds approved maximum size")
        return content


def api(path="", token=None, method="GET", body=None):
    return json.loads(fetch(BASE + path, token, method, body))


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def verify_release(release):
    require(release.get("id") == RELEASE_ID and release.get("tag_name") == TAG, "Release identity changed")
    require(not release.get("prerelease"), "Release unexpectedly marked pre-release")
    assets = {a["name"]: (a["size"], a.get("digest")) for a in release["assets"]}
    expected = {name: (size, "sha256:" + digest) for name, (size, digest) in ASSETS.items()}
    require(assets == expected, "Release ZIP filenames, sizes or digests differ from the approved assets")


def verify_stage(token):
    repo = api(token=token)
    require(repo.get("full_name") == REPO and repo.get("visibility") in ("private", "public"), "Repository identity or visibility changed")
    require(repo.get("default_branch") == "main" and not repo.get("archived"), "Repository default branch or archived status changed")
    tag = api(f"/git/ref/tags/{TAG}", token)
    require(tag["object"]["type"] == "commit" and tag["object"]["sha"] == COMMIT, "Approved release tag changed")
    head = api("/git/ref/heads/main", token)["object"]["sha"]
    require(head == os.environ.get("GITHUB_SHA"), "Main changed since workflow started; retry on the current committed workflow")
    delta = api(f"/compare/{COMMIT}...{head}", token)
    files = delta.get("files", [])
    require(delta.get("status") == "ahead" and
            len(files) == len(APPROVED_CHANGES) and
            {f["filename"] for f in files} == set(APPROVED_CHANGES) and
            all(f["status"] == APPROVED_CHANGES[f["filename"]][0] and
                (APPROVED_CHANGES[f["filename"]][1] is None or
                 f.get("sha") == APPROVED_CHANGES[f["filename"]][1])
                for f in files),
            "Main contains changes beyond the approved launch automation and funding configuration")
    release = api(f"/releases/{RELEASE_ID}", token)
    verify_release(release)
    return repo, release


def verify_public():
    repo = api()
    require(repo.get("visibility") == "public", "Repository is not yet anonymously visible")
    release = api(f"/releases/tags/{TAG}")
    verify_release(release)
    require(release.get("draft") is False, "Release is not yet anonymously published")
    index = fetch(RAW + "main/index.xml")
    require(sha256(index) == INDEX_DIGEST, "Public ReaPack index checksum mismatch")
    root = ET.fromstring(index)
    sources = root.findall(".//source")
    require(root.get("name") == "eowLabs" and len(sources) == 8, "Unexpected public ReaPack index structure")
    for source in sources:
        url = source.text.strip()
        digest = source.attrib["hash"]
        require(url.startswith(RAW + f"refs/tags/{TAG}/") and
                digest.startswith("1220") and len(digest) == 68,
                "Unexpected ReaPack source URL or digest")
        require(sha256(fetch(url)) == digest[4:], "A public ReaPack source checksum does not match")
    for name, (size, digest) in ASSETS.items():
        data = fetch(DOWNLOAD + name)
        require(len(data) == size and sha256(data) == digest, "A public release ZIP checksum does not match")
    print("Anonymous public verification passed: release, index, eight indexed sources, and both ZIPs.")


def public_with_retry():
    for attempt in range(6):
        try:
            verify_public()
            return
        except (RuntimeError, OSError, ValueError, KeyError, ET.ParseError):
            if attempt == 5:
                raise RuntimeError("Public verification did not complete; inspect the public release and rerun verification") from None
            print("Waiting for public access and download propagation...")
            time.sleep(15)


def main():
    event = os.environ.get("EOWLABS_LAUNCH_EVENT")
    require(os.environ.get("GITHUB_REPOSITORY") == REPO and os.environ.get("GITHUB_REF") == "refs/heads/main",
            "This workflow must run on the approved repository main branch")
    require(event in ("schedule", "workflow_dispatch"), "Unsupported invocation")
    now = datetime.now(timezone.utc)
    if event == "schedule" and not START <= now < END:
        print("Outside the one-time 2027 launch window; no action taken.")
        return
    token = os.environ.get("EOWLABS_LAUNCH_TOKEN", "")
    require(bool(token), "Repository launch secret is missing; no repository changes made")
    repo, release = verify_stage(token)
    if event == "workflow_dispatch":
        require(repo["visibility"] == "private" and release.get("draft") is True,
                "Preflight expected private repository and draft release")
        print("Read-only preflight passed: private repository, approved tag, validated funding configuration, validated release and matching ZIP assets.")
        return
    # The authenticated checks above must all pass before either write occurs.
    require(START <= datetime.now(timezone.utc) < END, "Launch window closed during preflight")
    if release["draft"]:
        updated = api(f"/releases/{RELEASE_ID}", token, "PATCH", {"draft": False, "make_latest": "true"})
        verify_release(updated)
        require(updated.get("draft") is False, "Release publication did not complete")
        print("Approved release published.")
    else:
        print("Release already published; no duplicate action.")
    if repo["visibility"] == "private":
        require(START <= datetime.now(timezone.utc) < END, "Launch window closed; repository stays private")
        updated = api(token=token, method="PATCH", body={"visibility": "public"})
        require(updated.get("visibility") == "public", "Repository visibility change not confirmed")
        print("Repository is public.")
    else:
        print("Repository already public; no duplicate visibility change.")
    public_with_retry()


if __name__ == "__main__":
    try:
        main()
    except urllib.error.HTTPError as exc:
        print(f"Launch stopped: GitHub returned HTTP {exc.code}. Check token permissions and repository state.", file=sys.stderr)
        sys.exit(1)
    except Exception as exc:
        # Error messages created by require() contain no secrets. Avoid dumping request objects or response bodies.
        print(f"Launch stopped: {exc}" if isinstance(exc, RuntimeError) else f"Launch stopped: {type(exc).__name__}", file=sys.stderr)
        sys.exit(1)
