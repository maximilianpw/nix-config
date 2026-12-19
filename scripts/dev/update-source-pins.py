#!/usr/bin/env python3
"""Refresh repository source pins without activating packages or containers."""

import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
# Commit-pinned projects track their default branch; release pins stay on stable tags.
FLAKE_INPUTS = {
    "jj-stack": ("bos/jj-stack", "commit"),
    "fleet": ("https://tangled.org/did:plc:hgwwcgbf7wbgnplnbov473yu", "release"),
    "loggle": ("https://tangled.org/did:plc:vulohidzhivifsyvmp3qltbb", "release"),
    "linrex": ("https://tangled.org/did:plc:sak5r5lb73ifchj3ivye42ob", "release"),
    "lanzaboote": ("nix-community/lanzaboote", "release"),
    "rex-rune": ("shuv1337/rex-rune", "release"),
    "herdr": ("ogulcancelik/herdr", "release"),
    "herdr-jj": ("https://tangled.org/did:plc:k6v63pn6bxnhpejkzr2ufgdg", "release"),
    "homelab-mcp": ("maximilianpw/homelab-mcp", "release"),
    "portfolio-tracker": ("maximilianpw/portfolio-tracker", "release"),
}
CONTAINERS = {
    # Executor's latest tag is still v1. Stay on the v2 release/beta line.
    "executor": ("homelab/executor.nix", "image", "ghcr.io/usefulsoftwareco/executor-selfhost", None),
    "maintainerr": ("homelab/media/companions.nix", "maintainerrImage", "ghcr.io/maintainerr/maintainerr", "latest"),
    "tdarr": ("homelab/media/companions.nix", "tdarrImage", "ghcr.io/haveagitgat/tdarr", "latest"),
    "kometa": ("homelab/media/companions.nix", "kometaImage", "docker.io/kometateam/kometa", "latest"),
}
FISH_PLUGINS = {"fish-foreign-env": "oh-my-fish/plugin-foreign-env"}
STABLE_VERSION = re.compile(r"v?(\d+(?:\.\d+){2,3})")
SRI = re.compile(r"sha256-[A-Za-z0-9+/]{43}=")


def command(*args, timeout=300, stdin=None):
    return subprocess.run(args, cwd=ROOT, check=True, input=stdin, stdout=subprocess.PIPE, timeout=timeout).stdout


def github(endpoint):
    return json.loads(command("gh", "api", endpoint, timeout=60))


def require_match(pattern, value, label):
    if not isinstance(value, str) or re.fullmatch(pattern, value) is None:
        raise ValueError(f"invalid {label}")
    return value


def replace_once(text, pattern, replacement):
    updated, count = re.subn(pattern, replacement, text, flags=re.MULTILINE)
    if count != 1:
        raise ValueError(f"expected one source field, found {count}; check the pin's file layout")
    return updated


def save(path, original, updated):
    if path.read_text() != original:
        raise ValueError(f"{path.relative_to(ROOT)} changed during discovery; retry")
    if original == updated:
        return
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as output:
            temporary = Path(output.name)
            output.write(updated)
        temporary.chmod(path.stat().st_mode & 0o777)
        os.replace(temporary, path)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


def stable_version(value):
    match = STABLE_VERSION.fullmatch(value)
    if match is None:
        raise ValueError("invalid stable version")
    return tuple(map(int, match[1].split(".")))


def github_tags(repo):
    for page in range(1, 11):
        batch = github(f"repos/{repo}/tags?per_page=100&page={page}")
        if not isinstance(batch, list):
            raise ValueError("expected GitHub tags")
        yield from (tag["name"] for tag in batch)
        if len(batch) < 100:
            break


def stable_tags(repo):
    if repo.startswith("https://"):
        refs = command("git", "ls-remote", "--tags", "--refs", repo, timeout=60)
        names = (line.partition(b"\trefs/tags/")[2].decode("ascii", errors="replace") for line in refs.splitlines())
    else:
        names = github_tags(repo)
    tags = {tag for tag in names if STABLE_VERSION.fullmatch(tag)}
    if not tags:
        raise ValueError(f"no stable tags found for {repo}")
    return sorted(tags, key=stable_version, reverse=True)


def has_flake_file(url):
    # Inspect Nix's fetched tree, not GitHub's contents API: archives can omit
    # files that are present in Git, and a fetch/auth failure is not absence.
    source = json.loads(command("nix", "flake", "prefetch", "--json", url))
    path = Path(source["storePath"])
    if not path.is_absolute():
        raise ValueError("flake prefetch returned a non-absolute store path")
    return (path / "flake.nix").is_file()


def latest_flake_tag(repo, prefix, current):
    for tag in stable_tags(repo):
        if stable_version(tag) < stable_version(current):
            break
        if has_flake_file(prefix + tag):
            return tag
        print(f"Skipping flake release: {repo} {tag} has no flake.nix in its fetched source")
    raise ValueError(f"no flake-compatible stable tag at or above {current} for {repo}; keeping the current pin")


def tags_containing(repo, commit):
    if repo.startswith("https://"):
        # ls-remote lists refs but can't prove ancestry. Only fetch history
        # while waiting for a release that includes an unreleased fix.
        with tempfile.TemporaryDirectory() as history:
            command("git", "clone", "--quiet", "--bare", repo, history)
            tags = command("git", "-C", history, "tag", "--contains", commit).decode("ascii", errors="replace")
        yield from sorted(filter(STABLE_VERSION.fullmatch, tags.splitlines()), key=stable_version, reverse=True)
        return
    for tag in stable_tags(repo):
        status = github(f"repos/{repo}/compare/{tag}...{commit}").get("status")
        if status not in ("behind", "identical"):
            return
        yield tag


def release_containing(repo, prefix, commit):
    for tag in tags_containing(repo, commit):
        if has_flake_file(prefix + tag):
            return tag
        print(f"Skipping flake release: {repo} {tag} has no flake.nix in its fetched source")
    return None


def release_pin(repo, url):
    if repo.startswith("https://"):
        prefix = f"git+{repo}?ref=refs/tags/"
        commit = re.fullmatch(re.escape(f"git+{repo}?") + r"(?:ref=main&)?rev=([0-9a-f]{40})", url)
        if commit:
            return prefix, commit[1]
    elif url.startswith("git+ssh:"):
        prefix = f"git+ssh://git@github.com/{repo}?ref=refs/tags/"
    else:
        prefix = f"github:{repo}/"
    if not url.startswith(prefix):
        raise ValueError("release input URL does not match its configured repository")
    return prefix, url[len(prefix):]


def update_flake_input(name):
    repo, policy = FLAKE_INPUTS[name]
    path = ROOT / "flake.nix"
    original = path.read_text()
    pattern = rf'((?:\b{re.escape(name)}\.url\s*=|\b{re.escape(name)}\s*=\s*\{{(?:\s*#[^\n]*)*\s*url\s*=)\s*")([^"]+)(";)'
    match = re.search(pattern, original)
    if match is None:
        raise ValueError(f"cannot find flake input {name}")
    url = match[2]
    if policy == "commit":
        prefix = f"github:{repo}/"
        require_match(re.escape(prefix) + r"[0-9a-f]{40}", url, "commit-pinned input URL")
        revision = require_match(r"[0-9a-f]{40}", github(f"repos/{repo}/commits/HEAD")["sha"], "GitHub commit")
        if not has_flake_file(prefix + revision):
            raise ValueError(f"upstream commit for {repo} has no flake.nix; keeping the current pin")
    else:
        prefix, current = release_pin(repo, url)
        if re.fullmatch(r"[0-9a-f]{40}", current):
            # A release-tracked input may wait on an unreleased fix; return to
            # releases once one contains that commit.
            revision = release_containing(repo, prefix, current)
            if revision is None:
                print(f"{name}: keeping unreleased commit {current} until a release contains it")
                return
        else:
            revision = latest_flake_tag(repo, prefix, current)
    updated = replace_once(original, pattern, lambda m: m[1] + prefix + revision + m[3])
    save(path, original, updated)
    print(f"{name}: {prefix}{revision}")


def update_container(name):
    # Every pinned image is public. Never send local registry logins: Docker
    # Hub's CLI login tokens expire and skopeo cannot refresh them.
    filename, field, repository, tag = CONTAINERS[name]
    path = ROOT / filename
    original = path.read_text()
    if tag is None:
        tags = json.loads(command("skopeo", "list-tags", "--no-creds", f"docker://{repository}"))["Tags"]
        candidates = []
        for candidate in tags:
            match = re.fullmatch(r"2\.(\d+)\.(\d+)(?:-beta\.(\d+))?", candidate)
            if match:
                candidates.append(((int(match[1]), int(match[2]), match[3] is None, int(match[3] or 0)), candidate))
        if not candidates:
            raise ValueError("no Executor v2 release tags found; check the registry")
        tag = max(candidates)[1]
    # Hash the registry's exact manifest bytes, including multi-platform indexes.
    # Inspect by that digest afterwards so a moving tag cannot race the platform check.
    raw = command("skopeo", "inspect", "--no-creds", "--raw", f"docker://{repository}:{tag}")
    manifest = json.loads(raw)
    if not isinstance(manifest, dict) or manifest.get("schemaVersion") != 2:
        raise ValueError("expected a v2 OCI/Docker manifest")
    digest = "sha256:" + hashlib.sha256(raw).hexdigest()
    image = f"{repository}@{digest}"
    metadata = json.loads(command("skopeo", "inspect", "--no-creds", "--override-os", "linux", "--override-arch", "amd64", f"docker://{image}"))
    if not isinstance(metadata, dict) or metadata.get("Os") != "linux" or metadata.get("Architecture") != "amd64":
        raise ValueError("container has no linux/amd64 image for Kim")
    pattern = rf'({re.escape(field)} = "){re.escape(repository)}@sha256:[0-9a-f]{{64}}(";)'
    updated = replace_once(original, pattern, lambda m: m[1] + image + m[2])
    save(path, original, updated)
    print(f"{name}: {tag} -> {image}")


def prefetch(url):
    result = json.loads(command("nix", "store", "prefetch-file", "--json", url, timeout=1800))
    return require_match(SRI, result["hash"], "prefetched SHA-256 SRI hash")


def update_fish_plugin(name):
    repository = FISH_PLUGINS[name]
    path = ROOT / "modules/shells/home.nix"
    original = path.read_text()
    result = json.loads(command("nix", "flake", "prefetch", "--json", f"github:{repository}"))
    revision = require_match(r"[0-9a-f]{40}", result["locked"]["rev"], "Fish plugin revision")
    hash_value = require_match(SRI, result["hash"], "Fish plugin hash")
    owner, repo = repository.split("/")
    pattern = rf'(owner = "{owner}";\s*repo = "{repo}";\s*rev = ")[^"]+(";\s*sha256 = ")[^"]+(";)'
    updated = replace_once(original, pattern, lambda m: m[1] + revision + m[2] + hash_value + m[3])
    save(path, original, updated)
    print(f"{name}: {revision}")


def update_agent_plugins():
    version = command("nix", "eval", "--raw", ".#packages.x86_64-linux.plannotator.version").decode().strip()
    require_match(r"\d+\.\d+\.\d+", version, "locked Plannotator version")
    changes = []
    for filename, pattern, value in [
        ("users/maxpw/files/editable/agents/claude/settings.json", r'("repo":\s*"backnotprop/plannotator",\s*"ref":\s*")[^"]+("\s*)', "v" + version),
        ("users/maxpw/files/editable/agents/opencode/cliproxyapi.json", r'("@plannotator/opencode@)[^"]+("\s*)', version),
    ]:
        path = ROOT / filename
        original = path.read_text()
        updated = replace_once(original, pattern, lambda m: m[1] + value + m[2])
        json.loads(updated)
        changes.append((path, original, updated))
    for path, original, updated in changes:
        save(path, original, updated)
    print(f"agent-plugins: Plannotator {version} (matching the locked CLI)")


def package_version(text):
    matches = re.findall(r'^  version = "([^"]+)";', text, re.MULTILINE)
    if len(matches) != 1:
        raise ValueError("expected one package version")
    return matches[0]


def update_obsidian():
    path = ROOT / "packages/obsidian.nix"
    original = path.read_text()
    tag = stable_tags("obsidianmd/obsidian-releases")[0]
    version = tag.removeprefix("v")
    if stable_version(version) < stable_version(package_version(original)):
        raise ValueError("Obsidian release is older than current pin; refusing downgrade")
    updated = replace_once(original, r'^(  version = ")[^"]+(";)', lambda m: m[1] + version + m[2])
    # Fetch both even at the same version, repairing any previously stale platform hash.
    for extension in ("AppImage", "dmg"):
        hash_value = prefetch(f"https://github.com/obsidianmd/obsidian-releases/releases/download/{tag}/Obsidian-{version}.{extension}")
        pattern = rf'(url = "\$\{{releases\}}/Obsidian-\$\{{version\}}\.{extension}";\s*hash = ")[^"]+(";)'
        updated = replace_once(updated, pattern, lambda m: m[1] + hash_value + m[2])
    save(path, original, updated)
    print(f"obsidian: {version} (Linux and macOS)")


def update_elyx():
    path = ROOT / "packages/elyx.nix"
    original = path.read_text()
    feed = command("curl", "-fsS", "https://updates.elyx.design/public/890bfdbe18a861eae8eb8d2a3ec8323a/latest-mac.yml", timeout=60)
    release = json.loads(command("nix", "shell", "--inputs-from", ".", "nixpkgs#yq-go", "--command", "yq", "-p", "yaml", "-o", "json", ".", "-", stdin=feed))
    version = require_match(r"[0-9]+\.[0-9]+\.[0-9]+", release["version"], "Elyx version")
    if stable_version(version) < stable_version(package_version(original)):
        raise ValueError("Elyx release is older than current pin; refusing downgrade")
    url = require_match(
        r"https://updates\.elyx\.design/public/builds/[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}/"
        + re.escape(f"Elyx-{version}-arm64-mac.zip"), release["path"], "Elyx download URL",
    )
    sri = "sha512-" + require_match(r"[A-Za-z0-9+/]{86}==", release["sha512"], "Elyx SHA-512")
    template = url.replace(f"Elyx-{version}-", "Elyx-${version}-")
    updated = replace_once(original, r'^  version = "[^"]+";', f'  version = "{version}";')
    updated = replace_once(updated, r'^    url = "[^"]+";', f'    url = "{template}";')
    updated = replace_once(updated, r'^    hash = "[^"]+";', f'    hash = "{sri}";')
    if updated != original:
        command("nix", "store", "prefetch-file", "--hash-type", "sha512", "--expected-hash", sri, url, timeout=1800)
        save(path, original, updated)
    print(f"elyx: {version}")


def update_crypt_mail():
    path = ROOT / "packages/crypt-mail.nix"
    original = path.read_text()
    feed = json.loads(command("curl", "-fsS", "https://anoma.ly/release/crypt/desktop/dev.json", timeout=60))
    if (feed["schema"], feed["app"], feed["artifact"], feed["channel"]) != (1, "crypt", "desktop", "dev"):
        raise ValueError("unexpected Crypt desktop release feed")
    release = feed["release"]
    # Crypt's Debian package rewrites 0.0.0-dev-N to 0.0.0+devN.
    tag = require_match(r"0\.0\.0-dev-[1-9]\d*", release["version"], "Crypt dev build")
    current = require_match(r"0\.0\.0\+dev[1-9]\d*", package_version(original), "Crypt pin")
    build = tag.split("-")[-1]
    if int(build) < int(current.split("+dev")[1]):
        raise ValueError("Crypt release is older than current pin; refusing downgrade")
    target = release["targets"]["linux-x64-deb"]
    digest = require_match(r"[a-f0-9]{64}", target["sha256"], "Crypt SHA-256")
    if target["url"] != f"/release/crypt/files/{digest}/Crypt-linux-x64.deb":
        raise ValueError("unexpected Crypt download path")
    url = "https://anoma.ly" + target["url"]
    sri = "sha256-" + base64.b64encode(bytes.fromhex(digest)).decode()
    version = "0.0.0+dev" + build
    updated = replace_once(original, r'^  version = "[^"]+";', f'  version = "{version}";')
    updated = replace_once(updated, r'^    url = "[^"]+";', f'    url = "{url}";')
    updated = replace_once(updated, r'^    hash = "[^"]+";', f'    hash = "{sri}";')
    if updated != original and prefetch(url) != sri:
        raise ValueError("Crypt download does not match release SHA-256")
    save(path, original, updated)
    print(f"crypt-mail: {version}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    standalone = {"agent-plugins": update_agent_plugins, "obsidian": update_obsidian, "crypt-mail": update_crypt_mail, "elyx": update_elyx}
    parser.add_argument("group", choices=["flake-inputs", "containers", "fish-plugins", *standalone])
    parser.add_argument("--skip", action="append", default=[], metavar="INPUT", help="flake input to leave pinned (repeatable)")
    args = parser.parse_args()
    if args.skip and args.group != "flake-inputs":
        parser.error("--skip applies only to flake-inputs")
    if args.group == "flake-inputs":
        tasks = [(name, lambda name=name: update_flake_input(name)) for name in FLAKE_INPUTS if name not in args.skip]
    elif args.group == "containers":
        tasks = [(name, lambda name=name: update_container(name)) for name in CONTAINERS]
    elif args.group == "fish-plugins":
        tasks = [(name, lambda name=name: update_fish_plugin(name)) for name in FISH_PLUGINS]
    else:
        tasks = [(args.group, standalone[args.group])]
    failed = []
    for name, update in tasks:
        try:
            update()
        except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
            print(f"Source pin update failed: {name}: {error}. Review partial changes and retry this group.", file=sys.stderr)
            failed.append(name)
    if failed:
        print(f"Source pin updates incomplete: {', '.join(failed)}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
