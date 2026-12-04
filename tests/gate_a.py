"""Direct Entra-user Gate A. No PAT, OAuth fallback, gateway, or shared identity."""

from __future__ import annotations

import argparse
import asyncio
import base64
import json
import logging
import os
from pathlib import Path
from datetime import timedelta
import re
import shutil
import subprocess
import time
from typing import Any

import httpx
import jsonschema
from mcp import ClientSession
from mcp.client.streamable_http import streamable_http_client

DBX_RESOURCE = "2ff814a6-3304-4ab8-85cb-cd0e6f879c1d"
WORKSPACE = "https://adb-7405604969099787.7.azuredatabricks.net"


def redact(text: str, token: str = "") -> str:
    if token:
        text = text.replace(token, "[REDACTED]")
    text = re.sub(r"(?i)Bearer\s+(?![A-Za-z_]+\s*=)[A-Za-z0-9._~+/-]+=*", "Bearer [REDACTED]", text)
    text = re.sub(r"eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+", "[JWT REDACTED]", text)
    text = re.sub(r"[\w.+%-]+@[\w.-]+\.[A-Za-z]{2,}", "[UPN REDACTED]", text)
    return text[:8192]


def az_json(arguments: list[str], config_directory: Path) -> dict[str, Any]:
    executable = shutil.which("az")
    if not executable:
        raise RuntimeError("Azure CLI is required.")
    environment = os.environ.copy()
    environment["AZURE_CONFIG_DIR"] = str(config_directory)
    result = subprocess.run(
        [executable, *arguments, "--only-show-errors", "--output", "json"],
        capture_output=True, text=True, env=environment, check=False,
    )
    if result.returncode:
        raise RuntimeError(f"Azure CLI failed: {redact(result.stderr)}")
    response = json.loads(result.stdout)
    if not isinstance(response, dict):
        raise ValueError("Expected an Azure CLI JSON object.")
    return response


def validate_identity(token: str, expected_user: str, tenant: str, *, audience: str = DBX_RESOURCE) -> None:
    # Diagnostic guard only; the actual endpoint must validate the signed token.
    parts = token.split(".")
    if len(parts) != 3:
        raise ValueError("Azure CLI did not return a JWT.")
    claims = json.loads(base64.urlsafe_b64decode(parts[1] + "=" * (-len(parts[1]) % 4)))
    identities = [claims.get(key, "") for key in ("upn", "preferred_username", "unique_name")]
    if claims.get("tid") != tenant or claims.get("aud") != audience or claims.get("exp", 0) <= time.time():
        raise ValueError("Wrong tenant/audience or expired Entra token; no MCP request sent.")
    if expected_user.casefold() not in [str(value).casefold() for value in identities]:
        raise ValueError("The token is not the expected demo user; no MCP request sent.")
    if not claims.get("oid"):
        raise ValueError("A delegated user oid is required.")


def tool_arguments(kind: str, tools: list[Any], space_id: str) -> tuple[str, dict[str, Any]]:
    if kind == "functions":
        matches = [tool for tool in tools if tool.name.endswith("sales_summary")]
        arguments: dict[str, Any] = {"region": "West"}
    else:
        matches = [tool for tool in tools if tool.name.endswith(f"query_space_{space_id}")]
        arguments = {"query": "What is my total sales revenue by region? Use the sales_daily table."}
        if len(matches) == 1 and "question" in matches[0].inputSchema.get("properties", {}):
            arguments = {"question": arguments["query"]}
    if len(matches) != 1:
        raise ValueError(f"Expected one known safe {kind} tool, found {len(matches)}; refusing an arbitrary tool call.")
    jsonschema.validate(arguments, matches[0].inputSchema)
    return matches[0].name, arguments


async def exercise_endpoint(
    url: str, token: str, kind: str, space_id: str,
    report: dict[str, Any], transport: httpx.AsyncBaseTransport | None = None,
) -> None:
    async def record_response(response: httpx.Response) -> None:
        if response.status_code >= 400:
            body = (await response.aread()).decode("utf-8", errors="replace")
            report["http_error"] = {
                "status": response.status_code,
                "www_authenticate": redact(response.headers.get("www-authenticate", ""), token),
                "body": redact(body, token),
            }

    async with httpx.AsyncClient(
        headers={"Authorization": f"Bearer {token}"}, timeout=httpx.Timeout(120, read=180),
        follow_redirects=False, event_hooks={"response": [record_response]}, transport=transport,
    ) as client:
        async with streamable_http_client(url, http_client=client) as (read, write, _):
            async with ClientSession(read, write, read_timeout_seconds=timedelta(seconds=180)) as session:
                initialized = await session.initialize()
                report["initialize"] = {"protocol_version": initialized.protocolVersion, "passed": True}
                tools: list[Any] = []
                cursor: str | None = None
                cursors: set[str] = set()
                while True:
                    listing = await session.list_tools(cursor=cursor)
                    tools.extend(listing.tools)
                    cursor = listing.nextCursor
                    if len(tools) > 200 or (cursor and cursor in cursors):
                        raise ValueError("Tool discovery exceeded the bounded demo scope or repeated a cursor.")
                    if not cursor:
                        break
                    cursors.add(cursor)
                report["tools_list"] = {"count": len(tools), "names": [tool.name for tool in tools]}
                name, arguments = tool_arguments(kind, tools, space_id)
                result = await session.call_tool(name, arguments)
                if result.isError:
                    raise RuntimeError(f"MCP tools/call returned isError: {redact(result.model_dump_json(), token)}")
                report["tools_call"] = {"name": name, "passed": True, "result_excerpt": redact(result.model_dump_json(), token)}


async def run_gate(arguments: argparse.Namespace, report: dict[str, Any]) -> None:
    directory = arguments.azure_config_dir.resolve()
    original = Path(os.environ.get("AZURE_CONFIG_DIR", str(Path.home() / ".azure"))).resolve()
    if directory == original or directory == (Path.home() / ".azure").resolve():
        raise ValueError("Gate A must use a separate user-A AZURE_CONFIG_DIR, never the operator/default profile.")
    if not directory.is_dir():
        raise ValueError("Sign in interactively as user A in the isolated Azure config directory first.")
    account = az_json(["account", "show"], directory)
    if account.get("tenantId") != arguments.tenant or account.get("user", {}).get("type") != "user":
        raise ValueError("The isolated profile is not a user in the demo tenant.")
    response = az_json(["account", "get-access-token", "--tenant", arguments.tenant, "--resource", DBX_RESOURCE], directory)
    token = response["accessToken"]
    validate_identity(token, arguments.user_a, arguments.tenant)
    report["identity"] = {"user_a_verified": True, "tenant_verified": True, "token_logged": False}
    path = "/api/2.0/mcp/functions/adv_mcp_demo/sales"
    if arguments.approved_function_suffix:
        path += "/sales_summary"
    for kind, route in (("functions", path), ("genie", f"/api/2.0/mcp/genie/{arguments.genie_space_id}")):
        endpoint: dict[str, Any] = {"url": WORKSPACE + route}
        report["endpoints"].append(endpoint)
        try:
            await exercise_endpoint(WORKSPACE + route, token, kind, arguments.genie_space_id, endpoint)
        except Exception as error:
            # SDK task groups wrap transport errors. Preserve the HTTP evidence above, not token-bearing tracebacks.
            endpoint["failed"] = True
            endpoint["error"] = redact(str(error), token)
            raise RuntimeError(f"{kind} Gate A failed. STOP; no auth/route fallback or later phase is allowed.") from None


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--azure-config-dir", required=True, type=Path)
    parser.add_argument("--tenant", required=True)
    parser.add_argument("--user-a", required=True)
    parser.add_argument("--genie-space-id", required=True)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--approved-function-suffix", action="store_true", help="Only after separate approval of the documented function-suffixed route.")
    arguments = parser.parse_args()
    if not re.fullmatch(r"[a-f0-9]{32}", arguments.genie_space_id):
        parser.error("Genie space ID must be 32 lowercase hexadecimal characters.")
    logging.disable(logging.CRITICAL)
    report: dict[str, Any] = {"passed": False, "endpoints": [], "route_fallback": False}
    code = 1
    try:
        asyncio.run(run_gate(arguments, report))
        report["passed"] = True
        code = 0
    except Exception as error:
        report["error"] = redact(str(error))
    arguments.output.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(report, indent=2)
    arguments.output.write_text(text, encoding="utf-8")
    print(text)
    return code


if __name__ == "__main__":
    raise SystemExit(main())
