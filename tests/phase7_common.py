"""Bounded official-SDK helpers for the measured Databricks MCP contracts."""

from __future__ import annotations

from contextlib import asynccontextmanager
from datetime import timedelta
from decimal import Decimal
import asyncio
import base64
import json
from pathlib import Path
import re
import subprocess
import time
from typing import Any, AsyncGenerator
from urllib.parse import urlsplit

import httpx
import jsonschema
from mcp import ClientSession
from mcp.client.streamable_http import streamable_http_client
from mcp.types import CallToolResult, Tool

from gate_a import WORKSPACE, redact, validate_identity
from gate5 import GATEWAY

SALES_QUERY = (
    "SELECT region, count(*) AS row_count, sum(revenue) AS total_sales "
    "FROM adv_mcp_demo.sales.sales_daily GROUP BY region ORDER BY region"
)
FINANCE_QUERY = "SELECT count(*) AS row_count FROM adv_mcp_demo.finance.brand_margin"
STORE_QUERY = (
    "SELECT region, count(DISTINCT store_id) AS store_count "
    "FROM adv_mcp_demo.sales.sales_daily GROUP BY region ORDER BY region"
)
EXPECTED = {
    "A": {"region": "West", "other": "East", "revenue": Decimal("3305949.12"), "finance": True},
    "B": {"region": "East", "other": "West", "revenue": Decimal("3304187.14"), "finance": False},
}
PENDING = {"PENDING", "RUNNING", "SUBMITTED", "FETCHING_METADATA", "FILTERING_CONTEXT", "ASKING_AI", "PENDING_WAREHOUSE", "EXECUTING_QUERY"}


def claims(token: str) -> dict[str, Any]:
    part = token.split(".")[1]
    return json.loads(base64.urlsafe_b64decode(part + "=" * (-len(part) % 4)))


def load_config(environment: str = "advmcp", config_file: Path | None = None) -> dict[str, Any]:
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9-]{0,62}", environment):
        raise ValueError("Invalid environment name.")
    if config_file is not None:
        config = json.loads(config_file.read_text(encoding="utf-8-sig"))
    else:
        root = Path(__file__).resolve().parents[1]
        result = subprocess.run(
            ["azd", "env", "get-values", "--environment", environment, "--output", "json"],
            capture_output=True, text=True, check=False,
        )
        if result.returncode:
            raise RuntimeError("Cannot load the ignored azd environment.")
        values = json.loads(result.stdout)
        directory = root.joinpath(".azure", environment)
        phase3 = json.loads(directory.joinpath("phase3-state.json").read_text(encoding="utf-8-sig"))
        phase4 = json.loads(directory.joinpath("phase4-state.json").read_text(encoding="utf-8-sig"))
        phase5 = json.loads(directory.joinpath("phase5-state.json").read_text(encoding="utf-8-sig"))
        if phase5["stage"] != "phase5-complete" or phase4["stage"] != "phase4-complete":
            raise ValueError("Completed Phase 4/5 configuration is required.")
        config = {
            "tenant": values["AZURE_TENANT_ID"], "gateway_app": phase4["gatewayAppId"],
            "client_app": phase4["clientAppId"], "space_id": phase3["genieSpaceId"],
            "user_a": values["DEMO_USER_A_UPN"], "user_b": values["DEMO_USER_B_UPN"],
            "gateway": phase5["apiUrl"],
        }
    if config["gateway"] != GATEWAY or config["tenant"] != "90c138d3-4b61-4f68-8edd-6af0424b2569":
        raise ValueError("Only the confirmed demo gateway/tenant may receive test tokens.")
    for key in ("gateway_app", "client_app"):
        if not re.fullmatch(r"[a-fA-F0-9-]{36}", config[key]):
            raise ValueError("Invalid app identifier.")
    if not re.fullmatch(r"[a-f0-9]{32}", config["space_id"]):
        raise ValueError("Invalid Genie space identifier.")
    if config["user_a"].casefold() == config["user_b"].casefold():
        raise ValueError("A and B must be distinct principals.")
    if any(not re.fullmatch(r"[A-Za-z0-9._+%-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}", config[key]) for key in ("user_a", "user_b")):
        raise ValueError("Invalid configured demo principal.")
    return config


def device_token(config: dict[str, Any], role: str) -> str:
    import msal

    app = msal.PublicClientApplication(
        config["client_app"], authority=f"https://login.microsoftonline.com/{config['tenant']}",
        token_cache=msal.TokenCache(),
    )
    flow = app.initiate_device_flow(scopes=[f"api://{config['gateway_app']}/mcp.access"])
    if "user_code" not in flow:
        raise RuntimeError("Device-code initiation failed: " + redact(str(flow.get("error", "unknown"))))
    print(f"\nSign in as demo user {role}, not the operator or the other analyst.", flush=True)
    print(flow["message"], flush=True)
    response = app.acquire_token_by_device_flow(flow)
    if "access_token" not in response:
        raise RuntimeError("Device-code sign-in failed: " + redact(str(response.get("error", "unknown")) + " " + str(response.get("error_description", ""))))
    token = response["access_token"]
    validate_gateway_user(token, config, role)
    return token


def validate_gateway_user(token: str, config: dict[str, Any], role: str) -> None:
    validate_identity(token, config["user_a" if role == "A" else "user_b"], config["tenant"], audience=config["gateway_app"])
    payload = claims(token)
    if payload.get("ver") != "2.0" or "mcp.access" not in payload.get("scp", "").split():
        raise ValueError("Expected delegated v2 mcp.access token.")


@asynccontextmanager
async def endpoint(
    url: str, token: str, report: dict[str, Any], transport: httpx.AsyncBaseTransport | None = None,
) -> AsyncGenerator[tuple[ClientSession, dict[str, Tool]], None]:
    parsed = urlsplit(url)
    allowed = url.startswith(GATEWAY + "/") or url.startswith(WORKSPACE + "/api/2.0/mcp/")
    if not allowed or parsed.query or parsed.fragment or parsed.username or "/../" in parsed.path:
        raise ValueError("Refusing an MCP endpoint outside the exact gateway/workspace.")

    async def record(response: httpx.Response) -> None:
        if response.status_code >= 400:
            report["http_error"] = {
                "status": response.status_code,
                "challenge": redact(response.headers.get("www-authenticate", ""), token),
                "body": redact((await response.aread()).decode("utf-8", errors="replace"), token),
            }

    report["url"] = url
    async with httpx.AsyncClient(
        headers={"Authorization": f"Bearer {token}"}, follow_redirects=False,
        timeout=httpx.Timeout(120, read=180), transport=transport,
        trust_env=not url.startswith(WORKSPACE), event_hooks={"response": [record]},
    ) as client:
        async with streamable_http_client(url, http_client=client) as (read, write, _):
            async with ClientSession(read, write, read_timeout_seconds=timedelta(seconds=180)) as session:
                initialized = await session.initialize()
                report["initialize"] = initialized.protocolVersion
                tools: dict[str, Tool] = {}
                cursor: str | None = None
                seen: set[str] = set()
                while True:
                    listing = await session.list_tools(cursor=cursor)
                    for tool in listing.tools:
                        if tool.name in tools:
                            raise ValueError("Duplicate tool name.")
                        tools[tool.name] = tool
                    cursor = listing.nextCursor
                    if len(tools) > 200 or (cursor and cursor in seen):
                        raise ValueError("Unbounded tool inventory.")
                    if not cursor:
                        break
                    seen.add(cursor)
                report["tools_list"] = sorted(tools)
                yield session, tools


class SqlFailure(RuntimeError):
    def __init__(self, status: dict[str, Any]) -> None:
        error = status.get("error", {})
        self.permission_denied = status.get("sql_state") == "42501" or bool(
            re.search(r"\bINSUFFICIENT_PERMISSIONS\b|\bPERMISSION_DENIED\b|SQLSTATE:\s*42501", str(error.get("message", "")))
        )
        self.sql_state = str(status.get("sql_state", "unknown"))
        super().__init__("SQL statement failed; permission denial=" + str(self.permission_denied) + "; raw details omitted.")


def result_payload(result: CallToolResult) -> dict[str, Any]:
    if isinstance(result.structuredContent, dict):
        payload = result.structuredContent
    else:
        text = [part.text for part in result.content if part.type == "text"]
        if len(text) != 1:
            raise ValueError("Expected one structured/JSON MCP result.")
        payload = json.loads(text[0])
    if not isinstance(payload, dict):
        raise ValueError("Expected an object MCP payload.")
    status = payload.get("status")
    if isinstance(status, dict) and status.get("state") == "FAILED":
        raise SqlFailure(status)
    if result.isError:
        raise RuntimeError("MCP tool returned isError; not treated as an expected permission denial.")
    return payload


async def call(session: ClientSession, tools: dict[str, Tool], name: str, arguments: dict[str, Any]) -> dict[str, Any]:
    if name not in tools:
        raise ValueError("Required known tool was not advertised: " + name)
    jsonschema.validate(arguments, tools[name].inputSchema)
    return result_payload(await session.call_tool(name, arguments))


def statement_rows(payload: dict[str, Any]) -> list[dict[str, Any]]:
    status = payload.get("status", {})
    if status.get("state") == "FAILED":
        raise SqlFailure(status)
    if status.get("state") != "SUCCEEDED":
        raise ValueError("SQL did not reach SUCCEEDED.")
    manifest = payload["manifest"]
    if manifest.get("truncated") or payload.get("truncated") or manifest.get("total_chunk_count", 1) > 1:
        raise ValueError("Incomplete/truncated SQL result.")
    columns = [column["name"] for column in manifest["schema"]["columns"]]
    result = payload.get("result", {})
    if "data_typed_array" in result:
        source = result["data_typed_array"]
    elif "data_array" in result:
        source = result["data_array"]
    elif manifest.get("total_row_count") == 0:
        source = []
    else:
        raise ValueError("Missing complete SQL row array.")
    rows = []
    for row in source:
        if isinstance(row, list):
            values = row
        else:
            values = []
            for value in row["values"]:
                if "str" in value:
                    values.append(value["str"])
                elif "string_value" in value:
                    values.append(value["string_value"])
                elif value.get("is_null") or value.get("null_value"):
                    values.append(None)
                else:
                    raise ValueError("Unsupported typed SQL cell.")
        if len(values) != len(columns):
            raise ValueError("SQL column/row width mismatch.")
        rows.append(dict(zip(columns, values, strict=True)))
    if manifest.get("total_row_count") != len(rows):
        raise ValueError("SQL row count does not match the manifest.")
    return rows


async def sql(session: ClientSession, tools: dict[str, Tool], query: str) -> list[dict[str, Any]]:
    tool = tools.get("execute_sql_read_only")
    if not tool or not tool.annotations or not tool.annotations.readOnlyHint or not query.startswith("SELECT ") or ";" in query:
        raise ValueError("Only predefined single read-only SELECTs may execute.")
    payload = await call(session, tools, tool.name, {"query": query})
    deadline = time.monotonic() + 600
    while payload.get("status", {}).get("state") in {"PENDING", "RUNNING"}:
        statement_id = payload["statement_id"]
        if not re.fullmatch(r"[a-f0-9-]{36}", statement_id) or time.monotonic() > deadline:
            raise TimeoutError("SQL polling exceeded the bounded statement scope.")
        await asyncio.sleep(2)
        payload = await call(session, tools, "poll_sql_result", {"statement_id": statement_id})
    return statement_rows(payload)


async def genie(session: ClientSession, tools: dict[str, Tool], space: str, query: str) -> list[dict[str, Any]]:
    payload = await call(session, tools, "query_space_" + space, {"query": "Execute exactly this read-only SQL and return its tabular result: " + query})
    deadline = time.monotonic() + 600
    while payload.get("status") != "COMPLETED":
        if payload.get("status") not in PENDING or time.monotonic() > deadline:
            raise RuntimeError("Genie failed or did not complete within ten minutes.")
        args = {"conversation_id": payload["conversationId"], "message_id": payload["messageId"]}
        if any(not re.fullmatch(r"[a-f0-9]{32}", value) for value in args.values()):
            raise ValueError("Invalid Genie polling identifiers.")
        await asyncio.sleep(3)
        payload = await call(session, tools, "poll_response_" + space, args)
    attachments = payload["content"].get("queryAttachments", [])
    if len(attachments) != 1:
        raise ValueError("Completed Genie response did not contain exactly one SQL result.")
    return statement_rows(attachments[0]["statement_response"])


def assert_sales(rows: list[dict[str, Any]], role: str) -> dict[str, Any]:
    expected = EXPECTED[role]
    if len(rows) != 1 or rows[0].get("region") != expected["region"] or int(rows[0]["row_count"]) != 12500 or Decimal(str(rows[0]["total_sales"])) != expected["revenue"]:
        raise ValueError("Unexpected caller-visible regions/count/revenue for user " + role)
    return {"region": expected["region"], "row_count": 12500, "total_sales": str(expected["revenue"])}


def assert_stores(rows: list[dict[str, Any]], role: str) -> dict[str, Any]:
    if len(rows) != 1 or rows[0].get("region") != EXPECTED[role]["region"] or int(rows[0]["store_count"]) != 10:
        raise ValueError("New tool/Genie leaked regions or returned an incorrect store count.")
    return {"region": EXPECTED[role]["region"], "store_count": 10}


async def config_once(token: str, role: str, state: dict[str, Any], report: dict[str, Any]) -> None:
    space = state["genie_space_id"]
    if not re.fullmatch(r"[a-f0-9]{32}", space) or state["apim_before"] != state["apim_after"]:
        raise ValueError("Invalid new-content state or APIM changed.")
    async with endpoint(GATEWAY + "/functions/adv_mcp_demo/sales", token, report.setdefault("functions", {})) as (session, tools):
        payload = await call(session, tools, "adv_mcp_demo__sales__store_count_by_region", {})
        report["functions"]["results"] = assert_stores(function_value(payload), role)
    async with endpoint(GATEWAY + "/genie/" + space, token, report.setdefault("genie", {})) as (session, tools):
        report["genie"]["results"] = assert_stores(await genie(session, tools, space, STORE_QUERY), role)
    report["passed"] = True


def function_value(payload: dict[str, Any]) -> Any:
    if payload.get("is_truncated") is not False or len(payload.get("rows", [])) != 1 or len(payload["rows"][0]) != 1:
        raise ValueError("Expected one complete scalar function result.")
    return json.loads(payload["rows"][0][0])


async def functions(session: ClientSession, tools: dict[str, Tool], role: str) -> dict[str, Any]:
    expected = EXPECTED[role]
    name = "adv_mcp_demo__sales__sales_summary"
    allowed = function_value(await call(session, tools, name, {"region": expected["region"]}))
    visible = assert_sales([allowed], role)
    denied = function_value(await call(session, tools, name, {"region": expected["other"]}))
    if int(denied["row_count"]) != 0 or Decimal(str(denied["total_sales"])) != 0:
        raise ValueError("Function expanded the caller's region permissions.")
    brands = function_value(await call(session, tools, "adv_mcp_demo__sales__top_brands_by_region", {"region": expected["region"], "n": 3}))
    if len(brands) != 3 or [item["rank"] for item in brands] != [1, 2, 3] or len({item["brand_id"] for item in brands}) != 3:
        raise ValueError("Top brands returned an unexpected ranking.")
    totals = [Decimal(str(item["total_sales"])) for item in brands]
    if any(value <= 0 or value > expected["revenue"] for value in totals) or totals != sorted(totals, reverse=True):
        raise ValueError("Top brands returned invalid or unordered sales totals.")
    return {"visible": visible, "other_region_rows": 0, "top_brands": 3}


async def negative_auth(token: str | None) -> dict[str, Any]:
    headers = {"Authorization": "Bearer " + token} if token else {}
    async with httpx.AsyncClient(follow_redirects=False, timeout=60) as client:
        response = await client.post(GATEWAY + "/functions/adv_mcp_demo/sales", headers=headers, json={})
    if response.status_code != 401 or not response.headers.get("www-authenticate", "").startswith("Bearer"):
        raise ValueError("Negative authentication must return 401 with a Bearer challenge.")
    return {"status": 401, "bearer_challenge": True}
