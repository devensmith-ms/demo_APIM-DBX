"""Probe public OAuth discovery, or explicitly copy a delegated token without printing it."""

from __future__ import annotations

import argparse
import json
import logging
import os
from pathlib import Path
import re
import subprocess
from typing import Any
from urllib.parse import urlsplit
from urllib.request import parse_http_list, parse_keqv_list

import httpx

from gate_a import redact
from phase7_common import GATEWAY, device_token, load_config

ORIGIN = "https://apim-advmcp-demo.azure-api.net"
METADATA = ORIGIN + "/.well-known/oauth-protected-resource"


def metadata_url(resource: str) -> str:
    parsed = urlsplit(resource)
    if parsed.scheme != "https" or parsed.netloc != urlsplit(ORIGIN).netloc or parsed.fragment:
        raise ValueError("Resource must use the exact demo gateway origin without a fragment.")
    if parsed.path and parsed.path != "/dbx-mcp" and not parsed.path.startswith("/dbx-mcp/"):
        raise ValueError("Resource is outside the MCP namespace.")
    return METADATA + parsed.path + ("?" + parsed.query if parsed.query else "")


def validate_metadata(resource: str, document: dict[str, Any], config: dict[str, Any]) -> None:
    if document.get("resource") != resource:
        raise ValueError("RFC9728 resource identifier does not exactly match the requested resource.")
    expected = {
        "authorization_servers": [f"https://login.microsoftonline.com/{config['tenant']}/v2.0"],
        "scopes_supported": [f"api://{config['gateway_app']}/mcp.access"],
        "bearer_methods_supported": ["header"],
    }
    for key, value in expected.items():
        if document.get(key) != value:
            raise ValueError(f"Unexpected protected-resource metadata: {key}.")


def validate_challenge(resource: str, response: httpx.Response, config: dict[str, Any]) -> None:
    challenge = response.headers.get("www-authenticate", "")
    if response.status_code != 401 or not challenge.startswith("Bearer "):
        raise ValueError("Protected MCP request must return 401/Bearer.")
    fields = parse_keqv_list(parse_http_list(challenge.removeprefix("Bearer ")))
    if fields.get("resource_metadata") != metadata_url(resource) or fields.get("scope") != f"api://{config['gateway_app']}/mcp.access":
        raise ValueError("Bearer challenge must identify the exact metadata URI and minimal gateway scope.")


def probe(config: dict[str, Any], transport: httpx.BaseTransport | None = None) -> dict[str, Any]:
    resources = [
        ORIGIN, GATEWAY,
        GATEWAY + "/functions/adv_mcp_demo/sales",
        GATEWAY + "/genie/" + config["space_id"],
        GATEWAY + "/sql",
        GATEWAY + "/genie/" + "0" * 32,
    ]
    report: dict[str, Any] = {"passed": False, "resources": [], "actual_client_sign_in_proven": False}
    with httpx.Client(follow_redirects=False, timeout=60, transport=transport) as client:
        for resource in resources:
            response = client.get(metadata_url(resource), headers={"Accept": "application/json"})
            if response.status_code != 200 or response.headers.get("content-type", "").split(";")[0] != "application/json":
                raise ValueError(f"Metadata request did not return HTTP 200/application-json: {metadata_url(resource)}")
            document = response.json()
            if not isinstance(document, dict):
                raise ValueError("Protected-resource metadata must be a JSON object.")
            validate_metadata(resource, document, config)
            if resource not in {ORIGIN, GATEWAY}:
                for headers in ({}, {"Authorization": "Bearer invalid-probe-token"}):
                    validate_challenge(resource, client.post(resource, headers=headers, json={}), config)
            report["resources"].append({"resource": resource, "metadata": metadata_url(resource), "passed": True})
        if client.get(METADATA + "/unrelated-api").status_code != 404:
            raise ValueError("Discovery must not advertise unrelated API resources.")
        if client.post(METADATA, json={}).status_code not in {404, 405}:
            raise ValueError("Discovery must expose GET only.")
        issuer = f"https://login.microsoftonline.com/{config['tenant']}/v2.0"
        oidc = client.get(issuer + "/.well-known/openid-configuration")
        if oidc.status_code != 200 or oidc.json().get("issuer") != issuer:
            raise ValueError("Entra OIDC issuer discovery did not match the confirmed tenant.")
    report["passed"] = True
    return report


def copy_token(config: dict[str, Any], role: str) -> None:
    if os.name != "nt":
        raise RuntimeError("Clipboard export requires Windows; no stdout or token-file fallback is permitted.")
    token = device_token(config, role)
    result = subprocess.run(
        [str(Path(os.environ["SystemRoot"]).joinpath("System32", "clip.exe"))],
        input=token, text=True, capture_output=True, check=False,
    )
    if result.returncode:
        raise RuntimeError("Clipboard copy failed; no token was printed or written to a custom file.")
    print("Gateway token copied to the clipboard. Paste only into the intended client password input, then clear the clipboard.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--environment", default="advmcp")
    parser.add_argument("--copy-token", action="store_true", help="Explicit fallback only: user token to Windows clipboard via stdin, never stdout/arguments/files.")
    parser.add_argument("--user", choices=["A", "B"], default="A")
    arguments = parser.parse_args()
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9-]{0,62}", arguments.environment):
        parser.error("Invalid environment name.")
    directory = Path(__file__).resolve().parents[1].joinpath(".azure", arguments.environment)
    if not directory.is_dir():
        parser.error("Use an existing local azd environment.")
    logging.disable(logging.CRITICAL)
    report: dict[str, Any] = {"passed": False, "actual_client_sign_in_proven": False}
    try:
        config = load_config(arguments.environment)
        if arguments.copy_token:
            copy_token(config, arguments.user)
            return 0
        report = probe(config)
    except Exception as error:
        report["error"] = redact(str(error))
    if not arguments.copy_token:
        output = directory.joinpath("phase8-discovery-result.json")
        output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
