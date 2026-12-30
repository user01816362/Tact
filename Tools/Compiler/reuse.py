"""Restore only the verified framework published by this repository."""
import hashlib
import json
import os
import plistlib
from pathlib import Path
import stat
import subprocess
import zipfile


def validate_entries(package, root):
    seen = set()
    total = 0
    for entry in package.infolist():
        path = entry.filename.rstrip("/")
        parts = path.split("/")
        if parts[0] == "__MACOSX":
            continue  # ditto resource fork metadata is never extracted
        mode = stat.S_IFMT(entry.external_attr >> 16)
        total += entry.file_size
        if (parts[0] != root or any(p in {"", ".", ".."} for p in parts)
                or "\\" in path or path.casefold() in seen
                or mode not in {0, stat.S_IFREG, stat.S_IFDIR}
                or total > 1024**3 or len(seen) >= 20000):
            raise ValueError(f"Invalid compiler archive entry {path!r}")
        seen.add(path.casefold())


def restore():
    env = os.environ
    if env.get("GITHUB_ACTIONS") != "true":
        raise RuntimeError("Compiler downloads are restricted to Actions")
    work = Path(env["TOOLCHAIN_WORK"])
    framework = env["FRAMEWORK_NAME"] + ".framework"
    name = framework + ".zip"
    repo = "repos/" + env["GITHUB_REPOSITORY"]
    release = json.loads(subprocess.check_output(["gh", "api", repo + "/releases/tags/compiler"]))
    if release["draft"] or not release["prerelease"]:
        raise ValueError("Expected the published compiler prerelease")
    assets = {item["name"]: item for item in release["assets"]}

    legacy = name not in assets and "LCToolchain.framework.zip" in assets
    if legacy:
        framework = "LCToolchain.framework"
        name = framework + ".zip"

    def fetch(filename, max_size):
        asset = assets[filename]
        if not 0 < asset["size"] <= max_size or asset["state"] != "uploaded":
            raise ValueError(f"Invalid release asset {filename}")
        destination = work / filename
        # Pin downloads to asset IDs even if another run moves the channel.
        with destination.open("xb") as output:
            subprocess.run(["gh", "api", f"{repo}/releases/assets/{asset['id']}",
                            "-H", "Accept: application/octet-stream"], stdout=output, check=True)
        digest = hashlib.sha256()
        with destination.open("rb") as data:
            for block in iter(lambda: data.read(1024 * 1024), b""):
                digest.update(block)
        if "sha256:" + digest.hexdigest() != asset["digest"] or destination.stat().st_size != asset["size"]:
            raise ValueError(f"GitHub digest or size mismatch for {filename}")
        return digest.hexdigest()

    fetch(name + ".sha256", 1024)
    digest = fetch(name, 256 * 1024**2)
    if (work / (name + ".sha256")).read_text().split() != [digest, name]:
        raise ValueError("Compiler checksum mismatch")
    with zipfile.ZipFile(work / name) as package:
        validate_entries(package, framework)
        for entry in package.infolist():
            if entry.filename.startswith(framework + "/"):
                file = Path(package.extract(entry, work / "stage"))
                if not entry.is_dir() and entry.external_attr >> 16 & 0o111:
                    file.chmod(0o755)
    if legacy:
        migrate(work, digest)
    print(f"Restored release asset {assets[name]['id']} with SHA-256 {digest}")


def migrate(work, digest):
    # Only the audited Tact 6.4.4 release can be migrated. All other versions need a source build.
    if digest != "9e8d36fa92c3760c53296eae837981fc8457c166e61d91862645906cd5e6eaed":
        raise ValueError("Unexpected predecessor. Build the compiler from source.")
    old = work / "stage/LCToolchain.framework"
    subprocess.run(["codesign", "--verify", str(old)], check=True)
    info = plistlib.loads((old / "Info.plist").read_bytes())
    if info["LCSwiftReleaseTag"] != os.environ["SWIFT_TAG"] or info.get("TactCompilerABI", 2) != 2:
        raise ValueError("Incompatible predecessor")
    folder = old.rename(work / "stage/TCToolchain.framework")
    binary = (folder / "LCToolchain").rename(folder / "TCToolchain")
    info["TactCompilerABI"] = 2
    info["CFBundleName"] = info["CFBundleExecutable"] = "TCToolchain"
    info["TCSwiftReleaseTag"] = info.pop("LCSwiftReleaseTag")
    info["TCBuiltWithSDKVersion"] = info.pop("LCBuiltWithSDKVersion")
    (folder / "Info.plist").write_bytes(plistlib.dumps(info))
    subprocess.run(["xcrun", "install_name_tool", "-id", "@rpath/TCToolchain.framework/TCToolchain", str(binary)], check=True)
    subprocess.run(["codesign", "--force", "--sign", "-", str(folder)], check=True)
    (work / "migrated").write_text(digest)


if __name__ == "__main__":
    restore()
