"""Run after nix run .#tailnet -- validate. No live credentials or control plane."""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import ClassVar
from urllib.parse import unquote

ORIGINAL = """{
    // Keep this comment.
    "groups": {"group:ops": ["test@example.com"]},
    "tagOwners": {"tag:homelab": ["autogroup:admin"]},
    "grants": [{"src":["group:ops"],"dst":["svc:otlp"],"ip":["tcp:443"]}],
    "autoApprovers": {"services": {"svc:otlp": ["tag:homelab"]}},
}"""


SETTINGS = {
    "aclsExternallyManagedOn": False,
    "aclsExternalLink": "",
    "devicesApprovalOn": True,
    "devicesAutoUpdatesOn": False,
    "devicesKeyDurationDays": 180,
    "usersApprovalOn": True,
    "usersRoleAllowedToJoinExternalTailnets": "admin",
    "postureIdentityCollectionOn": False,
    "routeSelection": "active-passive-failover",
}
DNS = {
    "nameservers": [{"address": "192.0.2.53", "useWithExitNode": True}],
    "splitDNS": {"corp.example.com": [{"address": "192.0.2.54"}]},
    "searchPaths": ["corp.example.com"],
    "preferences": {"overrideLocalDNS": True, "magicDNS": True},
}


def device(node_id, hostname, tags):
    return {
        "id": node_id.strip("nCTRL"),
        "nodeId": node_id,
        "hostname": hostname,
        "name": f"{hostname}.example.ts.net",
        "tags": tags,
        "keyExpiryDisabled": True,
        "authorized": True,
        "created": "",
        "expires": "",
    }


DEVICES = {
    "n1CNTRL": device("n1CNTRL", "atlas", ["tag:homelab"]),
    "n2CNTRL": device("n2CNTRL", "atlas", ["tag:homelab"]),
    "n3CNTRL": device("n3CNTRL", "laptop", []),
}


class ControlPlane(BaseHTTPRequestHandler):
    policy = ORIGINAL
    writes: ClassVar[list[str]] = []
    dns = DNS
    key_request = None
    roam = None
    missing = "svc:otlp"

    def log_message(self, *_):
        pass

    def respond(self, obj):
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write((obj if isinstance(obj, str) else json.dumps(obj)).encode())

    def do_GET(self):
        if self.path.endswith("/acl"):
            return self.respond(self.policy)
        if self.path.endswith("/settings"):
            return self.respond(SETTINGS)
        if self.path.endswith("/dns/configuration"):
            return self.respond(self.dns)
        node_id = self.path.split("?")[0].split("/")[-1]
        if "/device/" in self.path and node_id in DEVICES:
            return self.respond(DEVICES[node_id])
        if "/services/" in self.path or "/vip-services/" in self.path:
            name = unquote(self.path.split("/")[-1])
            if name == self.missing:
                return self.send_error(404)
            if name == "svc:roam":
                if self.roam is None:
                    return self.send_error(404)
                return self.respond(self.roam)
            return self.respond(
                {
                    "name": name,
                    "ports": ["tcp:443"],
                    "tags": ["tag:original"],
                    "comment": "Keep me",
                    "addrs": ["100.64.0.5"],
                }
            )
        self.send_error(404)

    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"])).decode()
        if self.path.endswith("/oauth/token"):
            assert "test-client-secret" in body
            return self.respond({"access_token": "fixture", "expires_in": 3600})
        if self.path.endswith("/keys"):
            ControlPlane.key_request = json.loads(body)
            return self.respond({"key": "tskey-auth-fixture"})
        if self.path.endswith("/dns/configuration"):
            self.writes.append("dns")
            ControlPlane.dns = json.loads(body)
            return self.respond(body)
        if self.path.endswith("/acl/validate"):
            return self.respond({})
        if self.path.endswith("/acl"):
            self.writes.append("acl")
            ControlPlane.policy = body
            return self.respond(body)
        self.send_error(404)

    def do_PUT(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if body.get("name") != "svc:roam":
            return self.send_error(400)
        self.writes.append("svc:roam")
        ControlPlane.roam = dict(body, addrs=["100.64.0.6"])
        self.respond(ControlPlane.roam)


def exercise(root, server):
    source = Path("infrastructure/tailscale")
    target = root / "infrastructure/tailscale"
    target.mkdir(parents=True)
    shutil.copy(source / ".terraform.lock.hcl", target)
    config = (source / "main.tf").read_text()
    assert config.count('base_url = "https://api.tailscale.com"') == 1
    (target / "main.tf").write_text(
        config.replace(
            'base_url = "https://api.tailscale.com"',
            f'''
  base_url = "http://127.0.0.1:{server.server_port}"
  oauth_client_id = ""
  oauth_client_secret = ""
  api_key = "fixture"''',
        )
    )
    cache = Path(os.getenv("XDG_STATE_HOME", Path.home() / ".local/state"))
    mirror = cache / "nix-config/tailscale/data/providers"
    if not mirror.is_dir():
        sys.exit("Run nix run .#tailnet -- validate first to cache the locked provider")
    (root / "tofu.rc").write_text(
        f'provider_installation {{\n filesystem_mirror {{\n path = "{mirror}"\n }}\n}}\n'
    )
    # Exercise the adoption sequence even after Kim starts advertising Roam.
    inventory = json.loads(Path(os.environ["TAILNET_INVENTORY"]).read_text())
    inventory["svc:roam"]["provisionOnly"] = True
    (root / "inventory.json").write_text(json.dumps(inventory))
    env = {
        "JSONC_PARSER": os.environ["JSONC_PARSER"],
        "TAILNET_INVENTORY": str(root / "inventory.json"),
        "PATH": os.environ["PATH"],
        "HOME": str(root),
        "XDG_STATE_HOME": str(root / "state"),
        "TF_CLI_CONFIG_FILE": str(root / "tofu.rc"),
        "SOPS_AGE_KEY_FILE": str(root / "age.key"),
        "HTTPS_PROXY": "http://127.0.0.1:1",
        "NO_PROXY": "127.0.0.1",
    }
    app = sys.argv[1]

    def run(action, success=True, args=()):
        result = subprocess.run(
            ["node", app, action, *args],
            check=False,
            cwd=root,
            env=env,
            input="yes\n" if action == "apply" else "",
            text=True,
            capture_output=True,
            timeout=120,
        )
        output = result.stdout + result.stderr
        assert success == (result.returncode == 0), output[-2200:]
        assert "test-client-secret" not in output
        if action == "apply":
            return output  # The operator sees the full diff at the confirmation prompt.
        for private in (
            "group:ops",
            "group:other",
            "Keep me",
            "tag:original",
            "test@example.com",
            "corp.example.com",
            "192.0.2.53",
        ):
            assert private not in output
        return output

    assert "SOPS" in run("import", False)
    (root / "secrets").mkdir()
    subprocess.run(
        ["age-keygen", "-o", env["SOPS_AGE_KEY_FILE"]], check=True, capture_output=True
    )
    recipient = subprocess.check_output(
        ["age-keygen", "-y", env["SOPS_AGE_KEY_FILE"]], text=True
    ).strip()
    fixture = "TAILSCALE_OAUTH_CLIENT_ID: test-client\nTAILSCALE_OAUTH_CLIENT_SECRET: test-client-secret\n"
    encrypted = subprocess.check_output(
        [
            "sops",
            "encrypt",
            "--age",
            recipient,
            "--input-type",
            "yaml",
            "--output-type",
            "yaml",
            "/dev/stdin",
        ],
        input=fixture,
        text=True,
        cwd=root,
    )
    (root / "secrets/tailscale.yaml").write_text(encrypted)
    config = root / "secrets/tailscale-config.yaml"
    (root / ".sops.yaml").write_text(f"creation_rules:\n  - age: {recipient}\n")
    bootstrap = {"tailnet": "fixture-tailnet", "roamUser": "owner@example.com"}

    def write_config(values):
        encrypted = subprocess.check_output(
            [
                "sops",
                "encrypt",
                "--filename-override",
                "secrets/tailscale-config.yaml",
                "--input-type",
                "json",
                "--output-type",
                "yaml",
            ],
            input=json.dumps(values),
            text=True,
            cwd=root,
            env=env,
        )
        config.write_text(encrypted)
        return encrypted

    encrypted = write_config(bootstrap)

    def read_config():
        assert not (target / "policy.hujson").exists()
        assert not (target / "services.json").exists()
        assert config.stat().st_mode & 0o077 == 0
        for private in (
            "fixture-tailnet",
            "owner@example.com",
            "Keep this comment",
            "svc:otlp",
            "Keep me",
            "tag:original",
            "corp.example.com",
            "n1CNTRL",
            "test-client-secret",
        ):
            assert private not in config.read_text()
        return json.loads(
            subprocess.check_output(
                ["sops", "decrypt", "--output-type", "json", str(config)],
                env=env,
                cwd=root,
            )
        )

    assert "Import the existing policy" in run("apply", False)
    assert "svc:otlp" in run("import", False)
    assert config.read_text() == encrypted
    assert "Import the existing policy" in run("apply", False)
    ControlPlane.missing = None
    # The fixture omits two settings, as the API does when a scope is missing.
    adopted = run("import")
    assert "Leaving https_enabled unmanaged" in adopted
    assert "Leaving network_flow_logging_on unmanaged" in adopted
    imported = read_config()
    settings = json.loads(imported["settings"])
    assert "https_enabled" not in settings
    assert settings["devices_key_duration_days"] == 180
    assert json.loads(imported["dns"])["nameservers"] == [
        {"address": "192.0.2.53", "use_with_exit_node": True}
    ]
    assert imported["policy"] == ORIGINAL
    assert imported["tailnet"] == bootstrap["tailnet"]
    services = json.loads(imported["services"])
    assert services["svc:otlp"] == {"tags": ["tag:original"], "comment": "Keep me"}
    assert services.keys() == {
        name for name, spec in inventory.items() if not spec["provisionOnly"]
    }
    # Upgrade a configuration saved before settings and DNS were managed.
    write_config({k: v for k, v in imported.items() if k not in ("settings", "dns")})
    assert "settings and DNS first" in run("apply", False)
    run("import")
    assert imported == read_config()
    ControlPlane.policy = ORIGINAL.replace("group:ops", "group:other")
    drift = run("stage-roam", False)
    assert "not clean" in drift, drift[-1800:]
    assert imported == read_config()
    ControlPlane.policy = ORIGINAL
    ControlPlane.dns = {**DNS, "nameservers": []}
    assert "update tailscale_dns_configuration.tailnet" in run("plan")
    ControlPlane.dns = DNS
    run("import")
    assert "Usage" in run("add-server", False, ["atlas"])
    assert "not the node ID" in run("add-server", False, ["other", "n1CNTRL"])
    assert "no tags" in run("add-server", False, ["laptop", "n3CNTRL"])
    assert imported == read_config()
    for node_id in ("n1CNTRL", "n2CNTRL"):  # The second is a rebuilt server.
        run("add-server", args=["atlas", node_id])
        assert json.loads(read_config()["servers"]) == {
            "atlas": {
                "node_id": node_id,
                "tags": ["tag:homelab"],
                "key_expiry_disabled": True,
            }
        }
        assert "0 to add, 0 to change, 0 to destroy" in run("plan")
    DEVICES["n2CNTRL"]["keyExpiryDisabled"] = False
    assert 'update tailscale_device_key.server["atlas"]' in run("plan")
    DEVICES["n2CNTRL"]["keyExpiryDisabled"] = True
    assert "tskey-auth-fixture" in run("auth-key")
    assert ControlPlane.key_request == {
        "capabilities": {
            "devices": {
                "create": {
                    "reusable": False,
                    "ephemeral": False,
                    "preauthorized": True,
                    "tags": ["tag:homelab"],
                }
            }
        },
        "expirySeconds": 3600,
    }
    state = root / "state/nix-config/tailscale/terraform.tfstate"
    assert "tskey-auth-fixture" not in state.read_text()
    assert "Provision svc:roam" in run("grant-roam", False)
    run("stage-roam")
    staged = read_config()
    assert staged["policy"] == ORIGINAL
    assert json.loads(staged["services"]) == {
        **services,
        "svc:roam": {"comment": "Pi Roam", "tags": []},
    }
    plan = run("plan")
    assert "1 to add, 0 to change, 0 to destroy" in plan, plan[-600:]
    assert 'create tailscale_service.https["svc:roam"]' in plan
    assert not ControlPlane.writes
    run("apply")
    run("grant-roam")
    assert "update tailscale_acl.policy" in run("plan")
    proposed = read_config()
    assert proposed["services"] == staged["services"]
    candidate = proposed["policy"]
    for entry in (
        "// Keep this comment.",
        "tagOwners",
        "group:ops",
        "svc:otlp",
        "owner@example.com",
    ):
        assert entry in candidate
    parsed = json.loads(
        candidate.replace("// Keep this comment.", "").replace(",\n}", "\n}")
    )
    assert parsed["grants"][-1] == {
        "src": ["owner@example.com"],
        "dst": ["svc:roam"],
        "ip": ["tcp:443"],
    }
    assert parsed["autoApprovers"]["services"] == {
        "svc:roam": ["tag:homelab"],
        "svc:otlp": ["tag:homelab"],
    }
    assert "owner@example.com" in run("apply")
    assert "already has policy entries" in run("grant-roam", False)
    run("import")
    config.write_text("policy: plaintext\n")
    assert "Cannot decrypt" in run("apply", False)
    assert ControlPlane.writes == ["svc:roam", "acl"]
    print(
        f"Imported {len(services)} fixture services. Verified clean plans, drift, servers, auth keys and both Roam changes."
    )


if __name__ == "__main__":
    with (
        tempfile.TemporaryDirectory() as tmp,
        ThreadingHTTPServer(("127.0.0.1", 0), ControlPlane) as server,
    ):
        threading.Thread(target=server.serve_forever, daemon=True).start()
        exercise(Path(tmp), server)
