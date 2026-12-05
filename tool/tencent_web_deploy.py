#!/usr/bin/env python3
"""Pull a verified Block Battle web build onto its Tencent Cloud host."""

import argparse
import fcntl
from hashlib import sha256
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import socket
import subprocess
import sys
import tarfile
import tempfile
import time
from urllib.request import Request, urlopen
from uuid import uuid4


ORIGIN = "https://h5.aigrowpark.com"
SITE = f"{ORIGIN}/block-battle/"
REPOSITORY = "a7345678/block-battle"
REF_URL = f"https://api.github.com/repos/{REPOSITORY}/git/ref/heads/web-production"
CONFIG = Path("/etc/block-battle-deploy.json")
PROGRAM = Path("/usr/local/sbin/block-battle-deploy")
UNIT = "block-battle-deploy"
RELEASES = ".block-battle-releases"
COMMIT = re.compile(r"[0-9a-f]{40}")
MIB = 1024 * 1024
EXISTING_GAME_INDEX = "1ede8e01d353525714e92eb2d439d40781b5c1db4b03e6cd77ecd436b1d7cbbf"


def download(url, limit, timeout=25):
    request = Request(url, headers={
        "Cache-Control": "no-cache",
        "User-Agent": "block-battle-deploy/1",
    })
    with urlopen(request, timeout=timeout) as response:
        body = response.read(limit + 1)
    if len(body) > limit:
        raise ValueError("The downloaded document exceeded its size limit.")
    return body


def web_indexes():
    roots = {
        Path(path) for path in (
            "/app", "/data", "/home", "/opt", "/srv", "/var/www", "/www",
            "/usr/share/nginx/html", "/usr/local/openresty/nginx/html",
        )
    }
    if shutil.which("docker"):
        try:
            containers = subprocess.check_output(
                ["docker", "ps", "-q"], universal_newlines=True, timeout=8
            ).split()
            if containers:
                sources = subprocess.check_output(
                    ["docker", "inspect", "--format",
                     "{{range .Mounts}}{{println .Source}}{{end}}", *containers],
                    universal_newlines=True, timeout=8,
                ).splitlines()
                roots.update(Path(source) for source in sources if source.startswith("/"))
        except (subprocess.SubprocessError, OSError):
            print("Docker mounts could not be inspected.", flush=True)
    for root in sorted(roots):
        if root == Path("/") or not root.is_dir():
            continue
        for directory, children, files in os.walk(root):
            current = Path(directory)
            if "index.html" in files:
                yield (current / "index.html").resolve()
            children[:] = [
                name for name in children
                if not name.startswith(".") and name != "node_modules"
                and len(current.relative_to(root).parts) < 5
            ]


def discover_web_root():
    homepage = sha256(download(f"{ORIGIN}/", 2 * MIB)).hexdigest()
    roots = set()
    game_roots = set()
    for index in set(web_indexes()):
        if index.is_file() and index.stat().st_size <= 2 * MIB:
            digest = sha256(index.read_bytes()).hexdigest()
            if digest == homepage:
                roots.add(index.parent)
            if digest == EXISTING_GAME_INDEX:
                game_roots.add(index.parent.parent)
    matches = roots & game_roots or roots or game_roots
    if len(matches) == 1:
        return matches.pop()
    if matches:
        print("Matching directories:", ", ".join(str(path) for path in sorted(matches)))
    raise RuntimeError("Could not identify one web root. Pass the confirmed directory with --web-root.")


def upstream_revision():
    revision = json.loads(download(REF_URL, MIB))["object"]["sha"]
    if not COMMIT.fullmatch(revision):
        raise ValueError("GitHub returned an invalid release revision.")
    return revision


def stage_release(revision, directory):
    data = download(f"https://codeload.github.com/{REPOSITORY}/tar.gz/{revision}", 80 * MIB)
    size = 0
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as archive:
        for member in archive:
            parts = PurePosixPath(member.name).parts
            if len(parts) < 3 or parts[1] != "block-battle":
                continue
            if ".." in parts or parts[0] == "/" or not (member.isdir() or member.isfile()):
                raise ValueError("Unexpected entry in the web release archive.")
            destination = directory.joinpath(*parts[2:])
            if member.isdir():
                destination.mkdir(parents=True, exist_ok=True)
                continue
            size += member.size
            if size > 160 * MIB:
                raise ValueError("The extracted web release exceeded its size limit.")
            destination.parent.mkdir(parents=True, exist_ok=True)
            with archive.extractfile(member) as source, destination.open("xb") as target:
                shutil.copyfileobj(source, target)
    index = (directory / "index.html").read_bytes()
    if b'<base href="/block-battle/">' not in index:
        raise ValueError("The release homepage does not match the production route.")
    for name in ("main.dart.js", "flutter_bootstrap.js", "privacy.html"):
        if not (directory / name).stat().st_size:
            raise ValueError(f"The web release is missing {name}.")
    if not COMMIT.fullmatch((directory / "revision.txt").read_text().strip()):
        raise ValueError("The web release is missing its source revision.")


def verify_public_release(directory):
    for suffix, file in (
        ("", "index.html"),
        ("?room=tbabc234", "index.html"),
        ("privacy.html", "privacy.html"),
        ("main.dart.js", "main.dart.js"),
        ("revision.txt", "revision.txt"),
    ):
        expected = (directory / file).read_bytes()
        if download(SITE + suffix, len(expected) + MIB, timeout=12) != expected:
            raise RuntimeError(f"The production response for {file} did not match the release.")


def replace_link(link, target, directory):
    pending = directory / ".pending-link"
    if pending.is_symlink():
        pending.unlink()
    pending.symlink_to(target, target_is_directory=True)
    os.replace(pending, link)


def activate(root, release):
    live = root / "block-battle"
    previous_link = os.readlink(live) if live.is_symlink() else None
    previous_path = None
    if previous_link is None and live.exists():
        previous_path = release.parent / f"original-{uuid4().hex}"
        live.rename(previous_path)
    switched = False
    try:
        replace_link(live, os.path.relpath(release, root), release.parent)
        switched = True
        for attempt in range(3):
            try:
                verify_public_release(release)
                break
            except (OSError, RuntimeError, ValueError):
                if attempt == 2:
                    raise
                time.sleep(3)
    except BaseException:
        if previous_link is not None:
            replace_link(live, previous_link, release.parent)
        else:
            if switched:
                live.unlink()
            if previous_path is not None:
                previous_path.rename(live)
        raise
    return previous_link


def sync(root):
    releases = root / RELEASES
    releases.mkdir(mode=0o755, exist_ok=True)
    with (releases / ".lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        revision = upstream_revision()
        release = releases / revision
        live = root / "block-battle"
        if live.is_symlink() and live.resolve() == release and release.is_dir():
            print("The latest web release is already live.")
            return
        if not release.exists():
            with tempfile.TemporaryDirectory(prefix=".stage-", dir=releases) as temporary:
                staged = Path(temporary) / "site"
                staged.mkdir(mode=0o755)
                stage_release(revision, staged)
                staged.rename(release)
        previous = activate(root, release)
        keep = {release}
        if previous:
            keep.add((root / previous).resolve())
        older = sorted(
            (path for path in releases.iterdir() if COMMIT.fullmatch(path.name)
             and path.is_dir() and not path.is_symlink() and path not in keep),
            key=lambda path: path.stat().st_mtime,
            reverse=True,
        )
        for obsolete in older[1:]:
            shutil.rmtree(obsolete)
        print(f"Verified {SITE} for source {(release / 'revision.txt').read_text().strip()}.")


def install(root, expected_host):
    if os.geteuid() != 0 or socket.gethostname().lower().split(".")[0] != expected_host.lower():
        raise RuntimeError(f"Run the installer as root on {expected_host}.")
    root = root.resolve() if root else discover_web_root()
    if not root.is_dir() or root == Path("/"):
        raise ValueError("The web root must be an existing site directory.")
    print(f"Web root: {root}", flush=True)
    units = Path("/etc/systemd/system")
    if Path(__file__).resolve() != PROGRAM.resolve():
        shutil.copyfile(__file__, PROGRAM)
    PROGRAM.chmod(0o755)
    CONFIG.write_text(json.dumps({"web_root": str(root)}) + "\n")
    writable_path = json.dumps(str(root).replace("%", "%%"), ensure_ascii=False)
    (units / f"{UNIT}.service").write_text(
        "[Unit]\nDescription=Publish the verified Block Battle web build\n"
        "Wants=network-online.target\nAfter=network-online.target\n\n"
        f"[Service]\nType=oneshot\nExecStart=/usr/bin/python3 {PROGRAM} sync\n"
        "TimeoutStartSec=4min\nUMask=0022\nNoNewPrivileges=yes\nPrivateTmp=yes\n"
        f"ProtectSystem=strict\nReadWritePaths={writable_path}\n"
    )
    (units / f"{UNIT}.timer").write_text(
        "[Unit]\nDescription=Check for a new Block Battle web build\n\n"
        "[Timer]\nOnBootSec=45s\nOnUnitInactiveSec=3min\nAccuracySec=15s\n\n"
        "[Install]\nWantedBy=timers.target\n"
    )
    subprocess.run(["systemctl", "daemon-reload"], check=True)
    subprocess.run(["systemctl", "enable", "--now", f"{UNIT}.timer"], check=True)
    try:
        subprocess.run(["systemctl", "start", f"{UNIT}.service"], check=True)
    except subprocess.CalledProcessError:
        subprocess.run(["journalctl", "-u", f"{UNIT}.service", "-n", "20", "--no-pager"])
        raise
    print("The first deployment was verified. The timer checks for updates every three minutes.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command")
    installer = commands.add_parser("install")
    installer.add_argument("--host", required=True, help="Expected hostname of the Tencent server")
    installer.add_argument("--web-root", type=Path, help="Root of the existing h5 virtual host")
    commands.add_parser("sync")
    options = parser.parse_args()
    if options.command is None:
        parser.error("choose install or sync")
    try:
        if options.command == "install":
            install(options.web_root, options.host)
        else:
            sync(Path(json.loads(CONFIG.read_text())["web_root"]))
    except (OSError, KeyError, RuntimeError, ValueError, subprocess.SubprocessError) as error:
        print(f"Block Battle deployment: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
