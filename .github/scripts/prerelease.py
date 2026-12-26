"""Validate the manual release request and publish only a verified draft."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

OWNER = "BadIdeaLab"
REPO = f"{OWNER}/E-viewer"
API = f"repos/{REPO}"
PACKAGES = ("E-viewer-android-unsigned.apk", "E-viewer-ios-unsigned.ipa")


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def check_request(env, manifest):
    require(env.get("GITHUB_REPOSITORY") == REPO and
            env.get("GITHUB_REF") == "refs/heads/main" and
            env.get("GITHUB_EVENT_NAME") == "workflow_dispatch" and
            env.get("GITHUB_ACTOR") == OWNER == env.get("GITHUB_TRIGGERING_ACTOR"),
            "Only BadIdeaLab can dispatch or rerun on main.")
    version = re.search(r"^version: (\d+\.\d+\.\d+)\+([1-9]\d*)$", manifest, re.M)
    require(version, "Missing app version.")
    tag = f"v{version[1]}-alpha.{version[2]}"
    require(env.get("RELEASE_TAG") == tag, f"Expected {tag}.")
    return tag


def inventory(directory):
    names = {name + suffix for name in PACKAGES for suffix in ("", ".sha256")}
    require({p.name for p in directory.iterdir()} == names, "Unexpected release files.")
    result = {}
    for name in sorted(names):
        path = directory / name
        require(path.is_file() and not path.is_symlink() and path.stat().st_size > 0, name)
        with path.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        result[name] = (path.stat().st_size, "sha256:" + digest)
    for name in PACKAGES:
        expected = result[name][1].split(":")[1] + "  " + name
        require((directory / (name + ".sha256")).read_text().rstrip("\n") == expected,
                f"Checksum mismatch: {name}")
    return result


def gh(*args):
    return subprocess.check_output(["gh", *args], text=True)


def api(path, *args):
    return json.loads(gh("api", path, *args))


def verify(release, tag, sha, files, draft):
    require(release["author"]["login"] == OWNER and release["tag_name"] == tag and
            release["target_commitish"] == sha and release["prerelease"] and
            release["draft"] is draft, "Release metadata mismatch.")
    assets = release["assets"]
    require(len(assets) == len(files) and
            {a["name"] for a in assets} == files.keys(), "Incorrect release files.")
    for asset in assets:
        require(asset["uploader"]["login"] == OWNER and asset["state"] == "uploaded" and
                (asset["size"], asset["digest"]) == files[asset["name"]],
                "Remote asset verification failed.")


def check_target(tag, sha):
    require(api(f"{API}/git/ref/heads/main")["object"]["sha"] == sha,
            "main moved; review the new commit before dispatching.")
    refs = api(f"{API}/git/matching-refs/tags/{tag}")
    require(not any(ref["ref"] == f"refs/tags/{tag}" for ref in refs), "Tag exists.")


def publish(tag, sha, directory):
    files = inventory(directory)
    require(os.environ.get("GH_TOKEN"), "Configure EVIEWER in prerelease.")
    require(api("user")["login"] == OWNER, "Release identity mismatch.")
    check_target(tag, sha)
    releases = gh("api", "--paginate", f"{API}/releases?per_page=100",
                  "--jq", ".[].tag_name").splitlines()
    require(tag not in releases, "Release or draft already exists. Review it manually.")
    notes = ("Unsigned Android 10+ and iOS 16+ builds. Verify the original files "
             "against their .sha256 checksums before signing locally. "
             "Use a test library and retain your original EPUBs.\n\n"
             f"Source: {sha} · [Build](https://github.com/{REPO}/actions/runs/"
             f"{os.environ['GITHUB_RUN_ID']})")
    if os.environ.get("READER_DIAGNOSTICS") == "true":
        notes = ("Diagnostic build: optional one-session scroll recording from the shelf. "
                 "Off by default, in memory only. No automatic uploads.\n\n" + notes)
    draft = api(f"{API}/releases", "-f", f"tag_name={tag}", "-f", f"target_commitish={sha}",
                "-f", f"name=E-viewer {tag}", "-f", f"body={notes}",
                "-F", "draft=true", "-F", "prerelease=true")
    endpoint = f"{API}/releases/{draft['id']}"
    verify(draft, tag, sha, {}, True)
    gh("release", "upload", tag, "--repo", REPO, *(str(directory / name) for name in files))
    verify(api(endpoint), tag, sha, files, True)
    check_target(tag, sha)
    api(endpoint, "--method", "PATCH", "-F", "draft=false",
        "-F", "prerelease=true", "-f", "make_latest=false")
    release = api(endpoint)
    verify(release, tag, sha, files, False)
    require(api(f"{API}/git/ref/tags/{tag}")["object"]["sha"] == sha, "Unexpected tag.")
    print(release["html_url"])


if __name__ == "__main__":
    requested = check_request(os.environ, Path("pubspec.yaml").read_text())
    if sys.argv[1:] == ["publish"]:
        publish(requested, os.environ["GITHUB_SHA"], Path("dist"))
    else:
        require(sys.argv[1:] == ["check"], "Expected check or publish.")
