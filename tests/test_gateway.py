"""Phase 7 real A/B device-code matrix; no token files or identity/route fallback."""

from __future__ import annotations

import argparse
import asyncio
from datetime import datetime, timezone
import hashlib
import json
import logging
from pathlib import Path
import re
import time
from typing import Any

from gate_a import DBX_RESOURCE, az_json, redact, validate_identity
from phase7_common import (
    EXPECTED, FINANCE_QUERY, GATEWAY, SALES_QUERY, SqlFailure, assert_sales, claims,
    config_once, device_token, endpoint, functions, genie, load_config, negative_auth, sql,
)


async def user_matrix(token: str, role: str, config: dict[str, Any], report: dict[str, Any]) -> None:
    async with endpoint(GATEWAY + "/functions/adv_mcp_demo/sales", token, report.setdefault("functions", {})) as (session, tools):
        report["functions"]["results"] = await functions(session, tools, role)
    async with endpoint(GATEWAY + "/genie/" + config["space_id"], token, report.setdefault("genie", {})) as (session, tools):
        report["genie"]["results"] = assert_sales(await genie(session, tools, config["space_id"], SALES_QUERY), role)
    async with endpoint(GATEWAY + "/sql", token, report.setdefault("sql", {})) as (session, tools):
        report["sql"]["results"] = assert_sales(await sql(session, tools, SALES_QUERY), role)
        try:
            finance = await sql(session, tools, FINANCE_QUERY)
        except SqlFailure as error:
            if EXPECTED[role]["finance"] or not error.permission_denied:
                raise
            report["finance"] = {"allowed": False, "permission_denial_verified": True}
        else:
            if not EXPECTED[role]["finance"] or len(finance) != 1 or int(finance[0]["row_count"]) != 20:
                raise ValueError("Finance access does not match the intended A/B permissions.")
            report["finance"] = {"allowed": True, "row_count": 20}
    report["passed"] = True


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--environment", default="advmcp")
    parser.add_argument("--defer-expired", action="store_true", help="Partial functional run only; exits 2, never marks full suite passed.")
    parser.add_argument("--config-once", action="store_true", help="Also test the newly created function/Genie for both users.")
    arguments = parser.parse_args()
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9-]{0,62}", arguments.environment):
        parser.error("Invalid environment name.")
    logging.disable(logging.CRITICAL)
    root = Path(__file__).resolve().parents[1]
    directory = root.joinpath(".azure", arguments.environment)
    if not directory.is_dir():
        parser.error("Use an existing local azd environment.")
    output = directory.joinpath("phase7-gateway-result.json")
    report: dict[str, Any] = {"passed": False, "users": {}, "negatives": {}, "private_only_proven": False}
    tokens: dict[str, str] = {}
    code = 1
    try:
        config = load_config(arguments.environment)
        new_state = None
        if arguments.config_once:
            new_state = json.loads(directory.joinpath("phase7-config-once-state.json").read_text(encoding="utf-8-sig"))
            if new_state["stage"] not in {"content-created-user-proof-pending", "user-proof-complete-apim-recheck-pending", "config-once-complete"}:
                raise ValueError("New content creation/ACLs have not completed.")
        for role in ("A", "B"):
            tokens[role] = device_token(config, role)
            print(f"User {role} identity verified; running read-only MCP assertions.", flush=True)
            if role == "B" and claims(tokens["A"])["oid"] == claims(tokens["B"])["oid"]:
                raise ValueError("A and B signed in as the same principal.")
            user_report: dict[str, Any] = {
                "device_code_user_verified": True,
                "oid_digest": hashlib.sha256(str(claims(tokens[role])["oid"]).lower().encode()).hexdigest(),
                "started_at_utc": datetime.now(timezone.utc).isoformat(),
            }
            report["users"][role] = user_report
            asyncio.run(user_matrix(tokens[role], role, config, user_report))
            if new_state is not None:
                asyncio.run(config_once(tokens[role], role, new_state, user_report.setdefault("config_once", {})))
            user_report["completed_at_utc"] = datetime.now(timezone.utc).isoformat()
            output.write_text(json.dumps(report, indent=2), encoding="utf-8")
            print(f"User {role}: region={EXPECTED[role]['region']}, rows=12500, finance={user_report['finance']['allowed']}", flush=True)
        print("\nMetric | User A | User B\nRegion | West | East\nVisible sales rows | 12500 | 12500\nFinance | Allowed (20 rows) | Permission denied\n", flush=True)
        if new_state is not None:
            new_state.update({"stage": "user-proof-complete-apim-recheck-pending", "a_b_mcp_verified": True})
            directory.joinpath("phase7-config-once-state.json").write_text(json.dumps(new_state, indent=2), encoding="utf-8")
        report["negatives"]["no_token"] = asyncio.run(negative_auth(None))
        wrong = az_json(
            ["account", "get-access-token", "--tenant", config["tenant"], "--resource", DBX_RESOURCE],
            directory.joinpath("gate-a-user-a"),
        )["accessToken"]
        validate_identity(wrong, config["user_a"], config["tenant"])
        tokens["wrong_audience"] = wrong
        report["negatives"]["wrong_audience"] = asyncio.run(negative_auth(wrong))
        if arguments.defer_expired:
            report["expired_token"] = {"status": "deferred", "passed": False, "reason": "A genuine signed expired access token is required; no forged JWT accepted."}
            code = 2
        else:
            expiration = int(claims(tokens["A"])["exp"])
            delay = max(0, expiration + 600 - int(time.time()))
            if delay > 7200:
                raise RuntimeError("Genuine token expiry exceeds the two-hour wait bound; expired test remains unproven.")
            report["expired_token"] = {"status": "waiting", "expires_at_unix": expiration, "passed": False}
            output.write_text(json.dumps(report, indent=2), encoding="utf-8")
            print(f"Keeping the genuine A token only in memory. Waiting {delay}s for expiry plus a ten-minute skew margin.", flush=True)
            time.sleep(delay)
            report["negatives"]["expired_token"] = asyncio.run(negative_auth(tokens["A"]))
            report["expired_token"] = {"status": "passed", "passed": True, "genuine_signed_token": True}
            report["passed"] = True
            code = 0
    except Exception as error:
        message = str(error)
        for token in tokens.values():
            message = redact(message, token)
        report["error"] = redact(message)
    output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report, indent=2))
    return code


if __name__ == "__main__":
    raise SystemExit(main())
