"""Initial-create-only operator setup; end-user assertions remain on MCP."""

from __future__ import annotations

import argparse
import hashlib
import json
import logging
import os
from pathlib import Path
import re
import socket
import time
import uuid
from typing import Any
import xml.etree.ElementTree as ET

import httpx

from gate_a import DBX_RESOURCE, WORKSPACE, az_json, redact
from phase7_common import SqlFailure, claims, load_config

FUNCTION = "adv_mcp_demo.sales.store_count_by_region"
TITLE = "Store Performance"


def require_jumpbox(config: dict[str, Any]) -> None:
    with httpx.Client(trust_env=False, timeout=5) as client:
        response = client.get("http://169.254.169.254/metadata/instance/compute?api-version=2021-02-01", headers={"Metadata": "true"})
    response.raise_for_status()
    expected = f"/subscriptions/{config['subscription']}/resourceGroups/rg-advmcp-demo/providers/Microsoft.Compute/virtualMachines/vm-advmcp-jump"
    if response.json().get("resourceId", "").casefold() != expected.casefold():
        raise ValueError("This operation must run on the existing demo jumpbox.")
    addresses = {entry[4][0] for entry in socket.getaddrinfo("adb-7405604969099787.7.azuredatabricks.net", 443)}
    if addresses != {"10.41.2.5"}:
        raise ValueError("The jumpbox must resolve the workspace only to 10.41.2.5.")


def apim_ids(config: dict[str, Any]) -> list[str]:
    root = f"/subscriptions/{config['subscription']}/resourceGroups/rg-advmcp-demo/providers/Microsoft.ApiManagement/service/apim-advmcp-demo"
    return [root, root + "/apis", root + "/apis/dbx-mcp", root + "/apis/dbx-mcp/operations",
            root + "/apis/dbx-mcp/policies/policy", root + "/backends/dbx-mcp-private",
            root + "/loggers/appinsights", root + "/diagnostics/applicationinsights",
            root + "/apis/dbx-mcp/diagnostics/applicationinsights"] + [
                root + "/namedValues/" + name for name in (
                    "tenant-id", "gateway-app-id", "demo-client-app-id", "vscode-client-app-id", "obo-mi-client-id", "dbx-resource-id",
                )
            ]


def assert_diagnostic_privacy(properties: dict[str, Any]) -> None:
    for side in ("frontend", "backend"):
        for direction in ("request", "response"):
            message = properties[side][direction]
            if message["body"]["bytes"] != 0 or message.get("headers"):
                raise ValueError("Current APIM diagnostics capture bodies/headers; stop before sending user tokens.")


def assert_policy_privacy(text: str) -> None:
    tree = ET.fromstring(text)
    if re.search(r"context\.(Request|Response)\.Body|log-to-eventhub|validate-content", text, re.I):
        raise ValueError("Current policy buffers/inspects MCP body content.")
    forwards = tree.findall(".//forward-request")
    if len(forwards) != 1 or forwards[0].get("buffer-response") != "false" or forwards[0].get("follow-redirects") != "false":
        raise ValueError("Streaming/redirect safety differs from the verified gateway.")
    for trace in tree.findall(".//trace"):
        if re.search(r"Body|Authorization|dbxToken|ficAssertion|userAssertion|callerJwt", ET.tostring(trace, encoding="unicode"), re.I):
            raise ValueError("Current trace includes sensitive context.")


class Operator:
    def __init__(self, config: dict[str, Any], directory: Path) -> None:
        self.config = config
        self.directory = directory.resolve()
        if self.directory == Path.home().joinpath(".azure").resolve():
            raise ValueError("Use an isolated operator profile.")
        token = az_json(["account", "get-access-token", "--tenant", config["tenant"], "--resource", DBX_RESOURCE], self.directory)["accessToken"]
        payload = claims(token)
        if payload.get("tid") != config["tenant"] or payload.get("aud") != DBX_RESOURCE or payload.get("oid") != config["operator_oid"] or payload.get("exp", 0) <= time.time():
            raise ValueError("The operator must match the recorded setup identity and Databricks audience.")
        self.token = token
        self.client = httpx.Client(headers={"Authorization": "Bearer " + token}, follow_redirects=False, trust_env=False, timeout=120)

    def close(self) -> None:
        self.client.close()
        self.token = ""

    def request(self, method: str, path: str, body: dict[str, Any] | None = None, *, absent_ok: bool = False) -> dict[str, Any] | None:
        allowed = (
            path == "/api/2.1/unity-catalog/functions/" + FUNCTION
            or path == "/api/2.0/genie/spaces"
            or bool(re.fullmatch(r"/api/2.0/genie/spaces/[a-f0-9]{32}", path))
            or bool(re.fullmatch(r"/api/2.0/permissions/genie/[a-f0-9]{32}", path))
            or path == "/api/2.0/sql/statements"
            or bool(re.fullmatch(r"/api/2.0/sql/statements/[a-f0-9-]{36}(/cancel)?", path))
        )
        if not allowed or method not in {"GET", "POST", "PATCH"}:
            raise ValueError("Refusing an operator API outside the exact config-once scope.")
        if method != "GET" and not (
            (method == "POST" and (path in {"/api/2.0/genie/spaces", "/api/2.0/sql/statements"} or path.endswith("/cancel")))
            or (method == "PATCH" and "/permissions/genie/" in path)
        ):
            raise ValueError("Refusing an unrelated operator mutation.")
        response = self.client.request(method, WORKSPACE + path, params=body if method == "GET" else None, json=body if method != "GET" else None)
        if absent_ok and response.status_code == 404:
            return None
        if not response.is_success:
            raise RuntimeError(f"Operator {method} {path} returned HTTP {response.status_code}; response omitted.")
        if response.status_code == 204:
            return {}
        return response.json()

    def statement(self, text: str) -> dict[str, Any]:
        response = self.request("POST", "/api/2.0/sql/statements", {
            "warehouse_id": self.config["warehouse_id"], "statement": text, "disposition": "INLINE",
            "format": "JSON_ARRAY", "wait_timeout": "10s", "on_wait_timeout": "CONTINUE",
            "row_limit": 100, "byte_limit": 1048576,
        })
        if response is None:
            raise ValueError("Missing statement response.")
        deadline = time.monotonic() + 600
        while response["status"]["state"] in {"PENDING", "RUNNING"}:
            if time.monotonic() > deadline:
                self.request("POST", "/api/2.0/sql/statements/" + response["statement_id"] + "/cancel", {})
                raise TimeoutError("Operator SQL timed out and cancellation was requested; inspect partial state.")
            time.sleep(3)
            polled = self.request("GET", "/api/2.0/sql/statements/" + response["statement_id"])
            if polled is None:
                raise ValueError("Missing statement polling result.")
            response = polled
        if response["status"]["state"] == "FAILED":
            raise SqlFailure(response["status"])
        if response["status"]["state"] != "SUCCEEDED" or response.get("manifest", {}).get("truncated"):
            raise ValueError("Operator SQL did not finish completely.")
        return response

    def fingerprint(self) -> str:
        token = az_json(["account", "get-access-token", "--subscription", self.config["subscription"], "--resource", "https://management.azure.com/"], self.directory)["accessToken"]
        payload = claims(token)
        if payload.get("tid") != self.config["tenant"] or payload.get("oid") != self.config["operator_oid"]:
            raise ValueError("Unexpected ARM operator identity.")
        snapshots = {}
        with httpx.Client(headers={"Authorization": "Bearer " + token, "Accept": "application/json"}, follow_redirects=False, timeout=60) as client:
            for resource_id in apim_ids(self.config):
                query = {"api-version": "2024-05-01"}
                if resource_id.endswith("/policies/policy"):
                    query["format"] = "xml"
                response = client.get("https://management.azure.com" + resource_id, params=query)
                if response.status_code != 200:
                    raise RuntimeError("APIM fingerprint read failed; body omitted.")
                data = response.json()
                if data.get("nextLink"):
                    raise ValueError("Paginated APIM inventory cannot prove configure-once.")
                if "/diagnostics/" in resource_id:
                    assert_diagnostic_privacy(data["properties"])
                if resource_id.endswith("/policies/policy"):
                    assert_policy_privacy(data["properties"]["value"])
                if isinstance(data.get("value"), list):
                    data["value"].sort(key=lambda entry: entry["id"])
                snapshots[resource_id] = data
        return hashlib.sha256(json.dumps(snapshots, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def genie_request(config: dict[str, Any]) -> dict[str, Any]:
    space = {
        "version": 2,
        "data_sources": {"tables": [{"identifier": "adv_mcp_demo.sales.sales_daily"}]},
        "instructions": {"text_instructions": [{
            "id": "00000000000000000000000000000002",
            "content": ["Use only row-filtered sales_daily. Count DISTINCT store_id by region to measure caller-visible stores. Never infer visibility from the unfiltered stores dimension."],
        }]},
    }
    return {"title": TITLE, "description": "Synthetic config-once store performance", "warehouse_id": config["warehouse_id"], "serialized_space": json.dumps(space)}


def prepare(config: dict[str, Any], operator: Operator, root: Path) -> dict[str, Any]:
    if operator.request("GET", "/api/2.1/unity-catalog/functions/" + FUNCTION, absent_ok=True) is not None:
        raise ValueError("New function already exists; do not overwrite or implicitly adopt it.")
    page: str | None = None
    seen: set[str] = set()
    while True:
        response = operator.request("GET", "/api/2.0/genie/spaces", {"page_size": 100, **({"page_token": page} if page else {})})
        if response is None:
            raise ValueError("Missing Genie inventory.")
        if any(space["title"] == TITLE for space in response.get("spaces", [])):
            raise ValueError("Store Performance already exists; explicit recovery is required.")
        next_page = response.get("next_page_token")
        if not next_page:
            break
        if next_page in seen or len(seen) >= 10:
            raise ValueError("Repeated/unbounded Genie inventory.")
        seen.add(next_page)
        page = next_page
    ddl = root.joinpath("sql", "phase7-store-count.sql").read_text(encoding="utf-8-sig")
    if not ddl.startswith("CREATE FUNCTION " + FUNCTION + "()") or re.search(r"\b(DROP|REPLACE|TRUNCATE|MODIFY)\b", ddl, re.I) or "session_user()" not in ddl or "security.user_region" not in ddl:
        raise ValueError("New function SQL must be initial-create and explicitly caller-safe.")
    grants = []
    for user in (config["user_a"], config["user_b"]):
        if not re.fullmatch(r"[A-Za-z0-9._+%-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}", user):
            raise ValueError("Invalid grant principal.")
        grants.append(f"GRANT EXECUTE ON FUNCTION {FUNCTION} TO `{user}`")
    run_id = config.get("run_id", uuid.uuid4().hex)
    if not re.fullmatch(r"[a-f0-9]{32}", run_id):
        raise ValueError("Invalid config-once plan nonce.")
    before = operator.fingerprint()
    if config.get("approved_apim_hash") and config["approved_apim_hash"] != before:
        raise ValueError("APIM changed since the host plan; review before adding any content.")
    return {"run_id": run_id, "function": ddl, "grants": grants, "genie": genie_request(config), "apim_before": before}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mode", choices=["Plan", "Apply", "Verify"], default="Plan")
    parser.add_argument("--environment", default="advmcp")
    parser.add_argument("--config", type=Path)
    parser.add_argument("--azure-config-dir", required=True, type=Path)
    parser.add_argument("--approve", action="store_true")
    parser.add_argument("--publish-receipt", action="store_true", help="Publish only non-secret object IDs/hashes on the jumpbox for host collection.")
    arguments = parser.parse_args()
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9-]{0,62}", arguments.environment):
        parser.error("Invalid environment.")
    if arguments.mode == "Apply" and not arguments.approve:
        parser.error("Apply needs --approve after a reviewed plan and fresh go.")
    logging.disable(logging.CRITICAL)
    root = Path(__file__).resolve().parents[1]
    directory = root.joinpath(".azure", arguments.environment)
    output = directory.joinpath("phase7-config-once-state.json")
    operator: Operator | None = None
    def save_state(state: dict[str, Any]) -> None:
        output.write_text(json.dumps(state, indent=2), encoding="utf-8")
        if arguments.publish_receipt:
            receipt = Path(os.environ["PUBLIC"]).joinpath("Documents", "AdvantageMcp", "phase7-config-once-state.json")
            receipt.parent.mkdir(parents=True, exist_ok=True)
            receipt.write_text(json.dumps(state, indent=2), encoding="utf-8")
    try:
        config = load_config(arguments.environment, arguments.config)
        if arguments.config is None:
            phase3 = json.loads(directory.joinpath("phase3-state.json").read_text(encoding="utf-8-sig"))
            phase4 = json.loads(directory.joinpath("phase4-state.json").read_text(encoding="utf-8-sig"))
            config.update({"subscription": phase4["subscriptionId"], "operator_oid": phase4["operatorObjectId"], "warehouse_id": phase3["warehouseId"]})
        if config["subscription"] != "82c65f50-9b41-45fe-b9f5-7539278c0f28" or not re.fullmatch(r"[a-f0-9]{16}", config["warehouse_id"]):
            raise ValueError("Unexpected setup target.")
        if arguments.mode == "Apply":
            require_jumpbox(config)
        operator = Operator(config, arguments.azure_config_dir)
        if arguments.mode == "Verify":
            state = json.loads(output.read_text(encoding="utf-8-sig"))
            if state["stage"] not in {"content-created-user-proof-pending", "user-proof-complete-apim-recheck-pending", "config-once-complete"} or operator.fingerprint() != state["apim_before"]:
                raise ValueError("Config-once state incomplete or APIM changed.")
            function = operator.request("GET", "/api/2.1/unity-catalog/functions/" + FUNCTION)
            space = operator.request("GET", "/api/2.0/genie/spaces/" + state["genie_space_id"], {"include_serialized_space": True})
            if not function or function.get("full_name") != FUNCTION or not space or space.get("title") != TITLE or space.get("warehouse_id") != config["warehouse_id"]:
                raise ValueError("New function/Genie identity mismatch.")
            if [table["identifier"] for table in json.loads(space["serialized_space"])["data_sources"]["tables"]] != ["adv_mcp_demo.sales.sales_daily"]:
                raise ValueError("New Genie must use only the row-filtered fact source.")
            if state.get("a_b_mcp_verified") is True:
                state["stage"] = "config-once-complete"
                save_state(state)
                print("Config-once passed: actual A/B MCP proofs plus final unchanged APIM fingerprint.")
                return 0
            print("Operator metadata/config fingerprint unchanged. Actual A/B MCP proofs are still required.")
            return 0
        if output.exists():
            raise ValueError("Config-once state already exists; verify/recover, never replay.")
        plan = prepare(config, operator, root)
        directory.mkdir(parents=True, exist_ok=True)
        directory.joinpath("phase7-config-once-plan.json").write_text(json.dumps(plan, indent=2), encoding="utf-8")
        print("Config-once plan: one new zero-argument function, two exact EXECUTE grants, one sales-only Genie and its two CAN_RUN grants. No APIM write.")
        if arguments.mode == "Plan":
            return 0
        state = {"stage": "create-started", "run_id": plan["run_id"], "apim_before": plan["apim_before"], "function": FUNCTION}
        save_state(state)
        operator.statement(plan["function"])
        state["stage"] = "function-created"
        save_state(state)
        for grant in plan["grants"]:
            operator.statement(grant)
        created = operator.request("POST", "/api/2.0/genie/spaces", plan["genie"])
        if created is None or not re.fullmatch(r"[a-f0-9]{32}", created.get("space_id", "")):
            raise ValueError("Genie create did not return a valid ID.")
        state.update({"stage": "genie-created-acl-pending", "genie_space_id": created["space_id"]})
        save_state(state)
        operator.request("PATCH", "/api/2.0/permissions/genie/" + state["genie_space_id"], {
            "access_control_list": [{"user_name": user, "permission_level": "CAN_RUN"} for user in (config["user_a"], config["user_b"])],
        })
        after = operator.fingerprint()
        if after != plan["apim_before"]:
            raise ValueError("APIM configuration changed during config-once; no success inferred.")
        state.update({"stage": "content-created-user-proof-pending", "apim_after": after})
        save_state(state)
        print("New content created; APIM fingerprint unchanged. A/B discovery/calls still pending.")
        return 0
    except Exception as error:
        print(redact(str(error), operator.token if operator else ""))
        return 1
    finally:
        if operator:
            operator.close()


if __name__ == "__main__":
    raise SystemExit(main())
