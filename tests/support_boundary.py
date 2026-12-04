"""Private jumpbox direct-versus-gateway same-user MCP comparison."""

from __future__ import annotations

import argparse
import asyncio
from datetime import datetime, timezone
import json
import logging
import os
from pathlib import Path
import re
from typing import Any

from gate_a import DBX_RESOURCE, WORKSPACE, az_json, redact, validate_identity
from phase7_admin import require_jumpbox
from phase7_common import GATEWAY, assert_sales, call, claims, endpoint, function_value, load_config, validate_gateway_user


async def compare(config: dict[str, Any], directory: Path, role: str, report: dict[str, Any]) -> None:
    direct = az_json(["account", "get-access-token", "--tenant", config["tenant"], "--resource", DBX_RESOURCE], directory)["accessToken"]
    gateway = az_json(["account", "get-access-token", "--tenant", config["tenant"], "--scope", f"api://{config['gateway_app']}/mcp.access"], directory)["accessToken"]
    validate_identity(direct, config["user_a" if role == "A" else "user_b"], config["tenant"])
    validate_gateway_user(gateway, config, role)
    if claims(direct)["oid"] != claims(gateway)["oid"]:
        raise ValueError("Direct and gateway tokens are not the same user.")
    results = []
    for label, base, token in (("direct", WORKSPACE + "/api/2.0/mcp", direct), ("gateway", GATEWAY, gateway)):
        entry: dict[str, Any] = {}
        report[label] = entry
        try:
            async with endpoint(base + "/functions/adv_mcp_demo/sales", token, entry) as (session, tools):
                payload = await call(session, tools, "adv_mcp_demo__sales__sales_summary", {"region": "West" if role == "A" else "East"})
                value = assert_sales([function_value(payload)], role)
                entry["normalized_result"] = value
                results.append(value)
        except Exception as error:
            raise RuntimeError(label + " MCP call failed: " + redact(str(error), token)) from None
    if results[0] != results[1]:
        raise ValueError("Same-user direct/gateway business results differ.")
    report.update({"same_principal_verified": True, "private_dns": "10.41.2.5", "identical": True, "passed": True})


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--environment", default="advmcp")
    parser.add_argument("--config", type=Path)
    parser.add_argument("--azure-config-dir", required=True, type=Path)
    parser.add_argument("--user", choices=["A", "B"], default="A")
    parser.add_argument("--publish-receipt", action="store_true")
    arguments = parser.parse_args()
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9-]{0,62}", arguments.environment):
        parser.error("Invalid environment.")
    if arguments.azure_config_dir.resolve() == Path.home().joinpath(".azure").resolve():
        parser.error("Use a separate analyst Azure CLI profile.")
    logging.disable(logging.CRITICAL)
    root = Path(__file__).resolve().parents[1]
    directory = root.joinpath(".azure", arguments.environment)
    directory.mkdir(parents=True, exist_ok=True)
    report: dict[str, Any] = {"passed": False, "role": arguments.user}
    code = 1
    try:
        config = load_config(arguments.environment, arguments.config)
        if arguments.config is None:
            phase4 = json.loads(directory.joinpath("phase4-state.json").read_text(encoding="utf-8-sig"))
            config["subscription"] = phase4["subscriptionId"]
        require_jumpbox(config)
        asyncio.run(compare(config, arguments.azure_config_dir.resolve(), arguments.user, report))
        if arguments.publish_receipt:
            if not re.fullmatch(r"[a-f0-9]{32}", config.get("run_id", "")):
                raise ValueError("A staged host-plan nonce is required for receipt publication.")
            receipt = {
                "run_id": config["run_id"], "passed": True, "role": arguments.user,
                "private_dns": "10.41.2.5", "identical": True, "same_principal_verified": True,
                "direct_result": report["direct"]["normalized_result"],
                "gateway_result": report["gateway"]["normalized_result"],
                "verified_at_utc": datetime.now(timezone.utc).isoformat(),
            }
            target = Path(os.environ["PUBLIC"]).joinpath("Documents", "AdvantageMcp", "phase7-support-result.json")
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(json.dumps(receipt, indent=2), encoding="utf-8")
        code = 0
    except Exception as error:
        report["passed"] = False
        report["error"] = redact(str(error))
    directory.joinpath("phase7-support-result.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report, indent=2))
    return code


if __name__ == "__main__":
    raise SystemExit(main())
