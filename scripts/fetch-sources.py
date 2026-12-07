#!/usr/bin/env python3
"""Fetch and materialize the exact Debian source versions used by this port."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from urllib.parse import quote
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parent.parent
LOCK = ROOT / "config/sources.lock.json"


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def dsc_fields(path):
    content = path.read_text(encoding="utf-8")
    fields = {}
    for line in content.splitlines():
        if line.startswith(("Source: ", "Version: ")):
            key, value = line.split(": ", 1)
            fields[key] = value
    marker = "Checksums-Sha256:\n"
    if marker not in content:
        raise ValueError(f"{path}: missing Checksums-Sha256")
    archive_files = []
    for line in content.split(marker, 1)[1].splitlines():
        if not line.startswith(" "):
            break
        parts = line.split()
        if len(parts) != 3:
            raise ValueError(f"{path}: malformed archive entry: {line}")
        archive_files.append(parts[2])
    return fields, archive_files


def verify_archives(entry, directory, check_hashes):
    package, version = entry["package"], entry["version"]
    dsc_name = f"{package}_{version}.dsc"
    dsc = directory / dsc_name
    if not dsc.is_file():
        raise ValueError(f"missing {dsc}")
    fields, archive_files = dsc_fields(dsc)
    if fields.get("Source") != package or fields.get("Version") != version:
        raise ValueError(f"{dsc}: source name or version differs from the lock")
    for filename in archive_files:
        if Path(filename).name != filename or not (directory / filename).is_file():
            raise ValueError(f"{dsc}: missing or unsafe archive name {filename}")
    if check_hashes:
        expected = entry["files"]
        if set(expected) != {dsc_name, *archive_files}:
            raise ValueError(f"{dsc}: archive list differs from the source lock")
        for filename, wanted in expected.items():
            actual = sha256(directory / filename)
            if actual != wanted:
                raise ValueError(f"{filename}: sha256 {actual} != locked {wanted}")
    return [dsc_name, *archive_files]


def verify(entry, directory, check_hashes):
    files = verify_archives(entry, directory, check_hashes)
    if not (directory / entry["tree"]).is_dir():
        raise ValueError(f"missing extracted tree {directory / entry['tree']}")
    return files


def from_apt(entry, stage):
    spec = f"{entry['package']}={entry['version']}"
    command = ["eatmydata", "apt-get", "source", "--download-only", spec]
    result = subprocess.run(command, cwd=stage, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, check=False)
    if result.returncode:
        raise RuntimeError(f"apt-get source {spec} failed:\n{result.stdout}")
    print(result.stdout, end="", flush=True)


def download(url, destination):
    request = Request(url, headers={"User-Agent": "wslg-debian-14-source-fetch/1"})
    with urlopen(request, timeout=120) as response, destination.open("wb") as out:
        shutil.copyfileobj(response, out)


def from_archive_url(entry, stage, url):
    dsc_name = f"{entry['package']}_{entry['version']}.dsc"
    download(url, stage / dsc_name)
    _, archive_files = dsc_fields(stage / dsc_name)
    base_url = url.rsplit("/", 1)[0] + "/"
    for filename in archive_files:
        if Path(filename).name != filename:
            raise ValueError(f"unsafe snapshot archive name: {filename}")
        download(base_url + quote(filename), stage / filename)


def pool_url(entry, mirror):
    pool_path = entry["snapshot_dsc_url"].split("/pool/", 1)[1]
    return mirror.rstrip("/") + "/pool/" + pool_path


def unpack(entry, stage, check_hashes):
    verify_archives(entry, stage, check_hashes)
    dsc = stage / f"{entry['package']}_{entry['version']}.dsc"
    command = ["dpkg-source", "-x"]
    if not check_hashes:
        command.append("--no-check")
    command.extend([str(dsc), str(stage / entry["tree"])])
    subprocess.run(command, cwd=stage, check=True)


def obtain(entry, source_dir, check_hashes):
    package = entry["package"]
    final_tree = source_dir / entry["tree"]
    final_dsc = source_dir / f"{package}_{entry['version']}.dsc"
    if final_tree.exists() or final_dsc.exists():
        verify(entry, source_dir, check_hashes)
        print(f"{package}: verified existing source tree", flush=True)
        return
    errors = []
    selected_mirror = os.environ.get("DEBIAN_MIRROR") or "http://deb.debian.org/debian"
    methods = [("apt index", from_apt),
               ("selected mirror pool", lambda e, s: from_archive_url(e, s, pool_url(e, selected_mirror)))]
    if not os.environ.get("DEBIAN_MIRROR"):
        methods.append(("USTC mirror pool", lambda e, s: from_archive_url(
            e, s, pool_url(e, "https://mirrors.ustc.edu.cn/debian"))))
    methods.append(("Debian Snapshot", lambda e, s: from_archive_url(e, s, e["snapshot_dsc_url"])))
    for label, method in methods:
        with tempfile.TemporaryDirectory(prefix=f".fetch-{package}-", dir=source_dir) as temp:
            stage = Path(temp)
            try:
                method(entry, stage)
                unpack(entry, stage, check_hashes)
                files = verify(entry, stage, check_hashes)
                targets = [*files, entry["tree"]]
                for filename in targets:
                    destination = source_dir / filename
                    if destination.exists():
                        raise ValueError(f"refusing to overwrite {destination}")
                for filename in targets:
                    destination = source_dir / filename
                    (stage / filename).rename(destination)
                print(f"{package}: fetched {entry['version']} via {label}", flush=True)
                return
            except (OSError, ValueError, RuntimeError, subprocess.CalledProcessError) as exc:
                errors.append(f"{label}: {exc}")
    raise RuntimeError(f"{package}: no usable locked source; " + " | ".join(errors))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, default=ROOT / "src")
    parser.add_argument("--lock-file", type=Path, default=LOCK)
    parser.add_argument("--check-only", action="store_true")
    args = parser.parse_args()
    setting = os.environ.get("WSLG_VERIFY_SOURCE_CHECKSUMS", "1")
    if setting not in ("0", "1"):
        parser.error("WSLG_VERIFY_SOURCE_CHECKSUMS must be 0 or 1")
    check_hashes = setting == "1"
    lock = json.loads(args.lock_file.read_text(encoding="utf-8"))
    if lock.get("format") != 1:
        parser.error("unsupported source lock format")
    source_dir = args.source_dir.resolve()
    source_dir.mkdir(parents=True, exist_ok=True)
    for entry in lock["sources"]:
        if args.check_only:
            verify(entry, source_dir, check_hashes)
            print(f"{entry['package']}: source verified", flush=True)
        else:
            obtain(entry, source_dir, check_hashes)
    if not args.check_only:
        artifact_dir = ROOT / "build/artifacts"
        artifact_dir.mkdir(parents=True, exist_ok=True)
        lines = [f"checksum_verification={setting}"]
        for entry in lock["sources"]:
            dsc = source_dir / f"{entry['package']}_{entry['version']}.dsc"
            lines.append(f"{entry['package']} version={entry['version']} dsc_sha256={sha256(dsc)}")
        lines.append("wslg_upstream_revision=" + (ROOT / "third_party/wslg/SOURCE_REVISION").read_text().strip())
        (artifact_dir / "sources.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, subprocess.CalledProcessError) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
