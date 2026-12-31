"""Update one mutable prerelease. Keep previous assets until replacement uploads verify."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

env = os.environ
repo = env["GITHUB_REPOSITORY"]
channel = sys.argv[1]
if channel not in {"compiler", "nightly"}:
    raise ValueError("Unknown release channel")
run = int(env["GITHUB_RUN_ID"])
attempt = int(env["GITHUB_RUN_ATTEMPT"])
sha = env["GITHUB_SHA"]
identity = f"{run}.{attempt}"
base = f"repos/{repo}"


def gh(*args):
    return subprocess.check_output(["gh", *args], text=True).strip()


def api(path, method="GET", **fields):
    args = ["api", f"{base}/{path}", "--method", method]
    for key, value in fields.items():
        args.extend(["-f", f"{key}={value}"])
    output = gh(*args)
    return json.loads(output) if output else None


def assets():
    return {a["name"]: a for a in api(f"releases/{release_id}/assets?per_page=100")}


def rename(asset, name):
    path = f"releases/assets/{asset['id']}"
    try:
        updated = api(path, "PATCH", name=name)
    except subprocess.CalledProcessError:
        # An upload can already have the requested name after a failed response.
        # Reconcile by ID before the rollback tries to restore the old name.
        updated = api(path)
        if updated.get("name") != name or updated.get("digest") != asset.get("digest"):
            raise
    if updated.get("id") != asset["id"] or updated.get("name") != name:
        raise RuntimeError(f"Could not confirm asset rename for {name}")


def delete(asset):
    api(f"releases/assets/{asset['id']}", "DELETE")


directory = Path("dist")
if channel == "nightly":
    names = {"Tact.ipa": "Tact.ipa"}
    title = "Tact Nightly"
    detail = "Unsigned iOS 27 IPA. Sign before installing."
else:
    swift = env["SWIFT_TAG"]
    names = {f"TCToolchain-{swift}.framework.zip": "TCToolchain.framework.zip"}
    if env["XCFRAMEWORK"] == "true":
        names[f"TCToolchain-{swift}.xcframework.zip"] = "TCToolchain.xcframework.zip"
    if env["STUDIO"] == "true":
        names["Tact+Studio.ipa"] = "Tact+Studio.ipa"
    title = "Tact Compiler"
    origin = "Reused published framework" if env["REUSE_COMPILER"] == "true" else "Built from source"
    detail = f"{swift} · Swift, Clang and LLD for ARM64 iOS 27. {origin}."

notes = (f"{detail}\n\nBuild [{identity}](https://github.com/{repo}/actions/runs/{run}/attempts/{attempt})"
         f" · [Commit {sha[:8]}](https://github.com/{repo}/commit/{sha})")
files = {}
for source, name in names.items():
    path = directory / source
    with path.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    if digest != (directory / (source + ".sha256")).read_text().split()[0]:
        raise ValueError(f"Bad checksum for {source}")
    output = directory / name
    path.replace(output)
    check = directory / (name + ".sha256")
    check.write_text(f"{digest}  {name}\n")
    files[name] = digest
    files[check.name] = hashlib.sha256(check.read_bytes()).hexdigest()

if channel == "compiler":
    notes += f"\n\nFramework SHA-256 {files['TCToolchain.framework.zip']}"

tags = json.loads(gh("release", "list", "--limit", "1000", "--json", "tagName"))
if channel not in {item["tagName"] for item in tags}:
    gh("release", "create", channel, "--target", sha, "--prerelease", "--latest=false",
       "--title", title, "--notes", notes, *(str(directory / n) for n in files))
    sys.exit(0)

release = api(f"releases/tags/{channel}")
release_id = release["id"]
if not release["prerelease"] or release.get("immutable"):
    raise RuntimeError("Refusing to replace a stable or immutable release")
old_sha = api(f"git/ref/tags/{channel}")["object"]["sha"]
if old_sha != sha and api(f"compare/{old_sha}...{sha}")["status"] != "ahead":
    raise RuntimeError("Refusing to move the channel backwards")
previous = assets()
if channel == "compiler" and env["REUSE_COMPILER"] == "true":
    framework = "TCToolchain.framework.zip"
    if framework not in previous:
        if previous.get("LCToolchain.framework.zip", {}).get("digest") != "sha256:9e8d36fa92c3760c53296eae837981fc8457c166e61d91862645906cd5e6eaed":
            raise RuntimeError("Unexpected framework before migration")
    elif previous[framework]["digest"] != "sha256:" + files[framework]:
        raise RuntimeError("Compiler changed during packaging. Run again with the current release.")
pending = f"pending-{identity}-"
backup = f"previous-{identity}-"
saved, promoted = {}, {}
try:
    with tempfile.TemporaryDirectory(dir=directory) as tmp:
        for name in files:
            os.link(directory / name, Path(tmp) / (pending + name))
        gh("release", "upload", channel, *(str(p) for p in Path(tmp).iterdir()))
    uploaded = assets()
    for name, digest in files.items():
        if uploaded[pending + name]["digest"] != "sha256:" + digest:
            raise ValueError(f"Uploaded digest mismatch for {name}")
    for name, asset in previous.items():
        rename(asset, backup + name)
        saved[name] = asset
    for name in files:
        asset = uploaded[pending + name]
        rename(asset, name)
        promoted[name] = asset
    gh("api", f"{base}/git/refs/tags/{channel}", "-X", "PATCH", "-f", f"sha={sha}", "-F", "force=true")
    api(f"releases/{release_id}", "PATCH", name=title, body=notes, target_commitish=sha)
except Exception:
    for name, asset in promoted.items():
        rename(asset, pending + name)
    for name, asset in saved.items():
        rename(asset, name)
    gh("api", f"{base}/git/refs/tags/{channel}", "-X", "PATCH", "-f", f"sha={old_sha}", "-F", "force=true")
    for name, asset in assets().items():
        if name.startswith(pending):
            delete(asset)
    raise
for asset in saved.values():
    delete(asset)
