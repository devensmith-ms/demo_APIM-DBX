"""Verify actual user-A gateway OBO/MCP, separately from direct Gate A."""

from __future__ import annotations

import argparse
import asyncio
import base64
from decimal import Decimal
import json
import logging
from pathlib import Path
import re
import subprocess
from typing import Any

from gate_a import az_json, exercise_endpoint, redact, validate_identity

GATEWAY = "https://apim-advmcp-demo.azure-api.net/dbx-mcp"


def verify_west_summary(endpoint: dict[str, Any]) -> None:
    result = json.loads(endpoint["tools_call"]["result_excerpt"])
    rows = result["structuredContent"]["rows"]
    if len(rows) != 1 or len(rows[0]) != 1:
        raise ValueError("Unexpected gateway function result shape.")
    summary = json.loads(rows[0][0])
    if (
        summary.get("region") != "West"
        or summary.get("row_count") != 12500
        or Decimal(str(summary.get("total_sales"))) != Decimal("3305949.12")
    ):
        raise ValueError("Gateway user A did not receive the verified West-only sales summary.")


async def run(root: Path, environment: str, report: dict[str, Any]) -> None:
    directory = root.joinpath(".azure", environment)
    state_path = directory.joinpath("phase5-state.json")
    state = json.loads(state_path.read_text(encoding="utf-8-sig"))
    phase4 = json.loads(directory.joinpath("phase4-state.json").read_text(encoding="utf-8-sig"))
    phase3 = json.loads(directory.joinpath("phase3-state.json").read_text(encoding="utf-8-sig"))
    if (
        state["stage"] not in {"configuration-verified-obo-pending", "phase5-complete"}
        or state["apiUrl"] != GATEWAY
        or state["gatewayAppId"] != phase4["gatewayAppId"]
        or phase4["stage"] != "phase4-complete"
    ):
        raise ValueError("Verified APIM configuration and exact Phase 4 gateway are required.")
    values_result = subprocess.run(
        ["azd", "env", "get-values", "--environment", environment, "--output", "json"],
        capture_output=True, text=True, check=False,
    )
    if values_result.returncode:
        raise RuntimeError("Cannot load the ignored azd environment.")
    values = json.loads(values_result.stdout)
    user_directory = directory.joinpath("gate-a-user-a").resolve()
    if user_directory == Path.home().joinpath(".azure").resolve():
        raise ValueError("The default/operator Azure profile must not be used for the user-A gate.")
    tenant = values["AZURE_TENANT_ID"]
    account = az_json(["account", "show"], user_directory)
    if account.get("tenantId") != tenant or account.get("user", {}).get("type") != "user":
        raise ValueError("The isolated profile is not a user in the demo tenant.")
    response = az_json(
        ["account", "get-access-token", "--tenant", tenant, "--scope", f"api://{phase4['gatewayAppId']}/mcp.access"],
        user_directory,
    )
    token = response["accessToken"]
    validate_identity(token, values["DEMO_USER_A_UPN"], tenant, audience=phase4["gatewayAppId"])
    part = token.split(".")[1]
    claims = json.loads(base64.urlsafe_b64decode(part + "=" * (-len(part) % 4)))
    if claims.get("ver") != "2.0" or "mcp.access" not in claims.get("scp", "").split():
        raise ValueError("A delegated v2 gateway mcp.access token is required.")
    report["identity"] = {"user_a_verified": True, "gateway_audience_verified": True, "token_logged": False}
    for kind, route in (
        ("functions", "/functions/adv_mcp_demo/sales"),
        ("genie", f"/genie/{phase3['genieSpaceId']}"),
    ):
        endpoint: dict[str, Any] = {"url": GATEWAY + route}
        report["endpoints"].append(endpoint)
        try:
            await exercise_endpoint(GATEWAY + route, token, kind, phase3["genieSpaceId"], endpoint)
            if kind == "functions":
                verify_west_summary(endpoint)
                endpoint["west_result_verified"] = True
        except Exception as error:
            endpoint["failed"] = True
            endpoint["error"] = redact(str(error), token)
            raise RuntimeError(f"Gateway {kind} OBO/MCP gate failed; no alternate identity or direct fallback.") from None
    state["stage"] = "phase5-complete"
    state_path.write_text(json.dumps(state, indent=2), encoding="utf-8")
    report["passed"] = True


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--environment", default="advmcp")
    arguments = parser.parse_args()
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9-]{0,62}", arguments.environment):
        parser.error("Invalid environment name.")
    logging.disable(logging.CRITICAL)
    root = Path(__file__).resolve().parents[1]
    if not root.joinpath(".azure", arguments.environment).is_dir():
        parser.error("Use an existing azd environment.")
    report: dict[str, Any] = {"passed": False, "endpoints": [], "route_fallback": False}
    code = 0
    try:
        asyncio.run(run(root, arguments.environment, report))
    except Exception as error:
        report["error"] = redact(str(error))
        code = 1
    output = root.joinpath(".azure", arguments.environment, "gate5-result.json")
    output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report, indent=2))
    return code


if __name__ == "__main__":
    raise SystemExit(main())
