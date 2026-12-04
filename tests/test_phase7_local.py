import copy
import base64
from io import StringIO
import json
from pathlib import Path
import time
import unittest
from unittest.mock import AsyncMock, MagicMock, patch

import httpx
from mcp import ClientSession
from mcp.types import CallToolResult, Tool, ToolAnnotations

import phase7_common as p7
import phase7_admin


def statement(state="SUCCEEDED", rows=None):
    if rows is None:
        rows = [{"values": [{"str": "West"}, {"str": "12500"}, {"str": "3305949.12"}]}]
    return {
        "statement_id": "01f1f025-e143-16d8-a421-5af2eb812b54",
        "status": {"state": state},
        "manifest": {
            "schema": {"columns": [{"name": "region"}, {"name": "row_count"}, {"name": "total_sales"}]},
            "total_row_count": len(rows), "total_chunk_count": 1, "truncated": False,
        },
        "result": {"data_typed_array": rows},
    }


def result(payload):
    return CallToolResult(content=[], structuredContent=payload, isError=False)


class ResultTests(unittest.TestCase):
    def test_live_privacy_checks_reject_body_capture_or_sensitive_trace(self):
        message = {"body": {"bytes": 0}, "headers": []}
        properties = {side: {direction: copy.deepcopy(message) for direction in ("request", "response")} for side in ("frontend", "backend")}
        phase7_admin.assert_diagnostic_privacy(properties)
        properties["backend"]["response"]["body"]["bytes"] = 1
        with self.assertRaises(ValueError):
            phase7_admin.assert_diagnostic_privacy(properties)
        text = Path(__file__).resolve().parents[1].joinpath("policies", "dbx-mcp.xml").read_text(encoding="utf-8-sig")
        phase7_admin.assert_policy_privacy(text)
        with self.assertRaises(ValueError):
            phase7_admin.assert_policy_privacy(text.replace("MCP request completed", 'context.Response.Body'))

    def test_device_code_rejects_the_other_analyst_without_silent_auth_fallback(self):
        config = {"tenant": "demo-tenant", "gateway_app": "gateway", "client_app": "client",
                  "user_a": "west@example.invalid", "user_b": "east@example.invalid"}
        payload = {"tid": "demo-tenant", "aud": "gateway", "oid": "actor-a",
                   "upn": "west@example.invalid", "ver": "2.0", "scp": "mcp.access", "exp": int(time.time()) + 600}
        token = "header." + base64.urlsafe_b64encode(json.dumps(payload).encode()).decode().rstrip("=") + ".signature"
        app = MagicMock()
        app.initiate_device_flow.return_value = {"user_code": "fixture", "message": "fixture sign-in"}
        app.acquire_token_by_device_flow.return_value = {"access_token": token}
        with patch("msal.PublicClientApplication", return_value=app), patch("sys.stdout", new=StringIO()):
            with self.assertRaises(ValueError):
                p7.device_token(config, "B")
        app.acquire_token_silent.assert_not_called()
        app.acquire_token_by_device_flow.assert_called_once()

    def test_config_plan_rejects_existing_objects_and_grant_injection(self):
        operator = MagicMock(spec=phase7_admin.Operator)
        operator.request.side_effect = lambda method, path, *args, **kwargs: None if "unity-catalog/functions/" in path else {"spaces": []}
        operator.fingerprint.return_value = "f" * 64
        config = {"user_a": "west@example.invalid", "user_b": "east@example.invalid",
                  "warehouse_id": "0123456789abcdef", "run_id": "a" * 32}
        root = Path(__file__).resolve().parents[1]
        plan = phase7_admin.prepare(config, operator, root)
        self.assertEqual(len(plan["grants"]), 2)
        self.assertTrue(all("EXECUTE ON FUNCTION adv_mcp_demo.sales.store_count_by_region" in value for value in plan["grants"]))
        sources = json.loads(plan["genie"]["serialized_space"])["data_sources"]["tables"]
        self.assertNotIn({"identifier": "adv_mcp_demo.sales.stores"}, sources)
        config["user_b"] = "east` injected@example.invalid"
        with self.assertRaises(ValueError):
            phase7_admin.prepare(config, operator, root)
        operator.statement.assert_not_called()
        operator.request.side_effect = lambda *args, **kwargs: {"full_name": phase7_admin.FUNCTION}
        with self.assertRaises(ValueError):
            phase7_admin.prepare(config, operator, root)

    def test_proto_and_genie_rows_match_but_truncation_or_cross_region_does_not_pass(self):
        payload = statement()
        rows = p7.statement_rows(payload)
        self.assertEqual(p7.assert_sales(rows, "A")["row_count"], 12500)
        genie = copy.deepcopy(payload)
        genie["result"] = {"data_array": [{"values": [
            {"string_value": "West"}, {"string_value": "12500"}, {"string_value": "3305949.12"},
        ]}]}
        self.assertEqual(p7.statement_rows(genie), rows)
        with self.assertRaises(ValueError):
            p7.assert_sales(rows, "B")
        payload["manifest"]["truncated"] = True
        with self.assertRaises(ValueError):
            p7.statement_rows(payload)

    def test_sql_failed_inside_successful_mcp_envelope_is_not_a_pass(self):
        payload = {"status": {"state": "FAILED", "sql_state": "42501", "error": {
            "error_code": "BAD_REQUEST", "message": "[INSUFFICIENT_PERMISSIONS] private details must not appear",
        }}}
        with self.assertRaises(p7.SqlFailure) as raised:
            p7.result_payload(result(payload))
        self.assertTrue(raised.exception.permission_denied)
        self.assertNotIn("private details", str(raised.exception))
        payload["status"]["sql_state"] = "42000"
        payload["status"]["error"]["message"] = "syntax error"
        with self.assertRaises(p7.SqlFailure) as syntax:
            p7.result_payload(result(payload))
        self.assertFalse(syntax.exception.permission_denied)

    def test_incomplete_or_count_mismatched_results_are_rejected(self):
        payload = statement()
        payload["manifest"]["total_row_count"] = 2
        with self.assertRaises(ValueError):
            p7.statement_rows(payload)
        with self.assertRaises(ValueError):
            p7.statement_rows(statement(state="RUNNING"))
        with self.assertRaises(ValueError):
            p7.function_value({"is_truncated": True, "rows": [['{"region":"West"}']]})


class PollTests(unittest.IsolatedAsyncioTestCase):
    async def test_sdk_auth_rejection_is_redacted_without_alternate_route(self):
        requests = []
        def handler(request):
            requests.append(request)
            return httpx.Response(401, headers={"www-authenticate": 'Bearer error="invalid_token"'}, text='fixture-token west@example.invalid')
        report = {}
        with self.assertRaises(Exception):
            async with p7.endpoint(p7.GATEWAY + "/sql", "fixture-token", report, httpx.MockTransport(handler)):
                self.fail("Rejected authentication must not yield a session.")
        self.assertEqual(report["http_error"]["status"], 401)
        self.assertNotIn("fixture-token", json.dumps(report))
        self.assertNotIn("west@example.invalid", json.dumps(report))
        self.assertTrue(all(str(request.url).startswith(p7.GATEWAY) for request in requests))

    async def test_sql_uses_read_only_tool_and_polls_real_terminal_state(self):
        session = AsyncMock(spec=ClientSession)
        session.call_tool.side_effect = [
            result({"statement_id": "01f1f025-e143-16d8-a421-5af2eb812b54", "status": {"state": "PENDING"}}),
            result(statement()),
        ]
        tools = {
            "execute_sql_read_only": Tool(name="execute_sql_read_only", inputSchema={"type": "object", "required": ["query"]}, annotations=ToolAnnotations(readOnlyHint=True)),
            "poll_sql_result": Tool(name="poll_sql_result", inputSchema={"type": "object", "required": ["statement_id"]}),
        }
        with patch("phase7_common.asyncio.sleep", new=AsyncMock()):
            rows = await p7.sql(session, tools, p7.SALES_QUERY)
        self.assertEqual(rows[0]["region"], "West")
        self.assertEqual(session.call_tool.call_args_list[0].args[0], "execute_sql_read_only")
        self.assertEqual(session.call_tool.call_args_list[1].args[0], "poll_sql_result")
        with self.assertRaises(ValueError):
            await p7.sql(session, tools, "DELETE FROM adv_mcp_demo.sales.sales_daily")

    async def test_genie_pending_is_polled_and_failed_is_not_completion(self):
        session = AsyncMock(spec=ClientSession)
        session.call_tool.side_effect = [
            result({"status": "ASKING_AI", "conversationId": "a" * 32, "messageId": "b" * 32}),
            result({"status": "COMPLETED", "content": {"queryAttachments": [{"statement_response": statement()}]}}),
        ]
        tools = {
            "query_space_" + "c" * 32: Tool(name="query_space_" + "c" * 32, inputSchema={"type": "object"}),
            "poll_response_" + "c" * 32: Tool(name="poll_response_" + "c" * 32, inputSchema={"type": "object"}),
        }
        with patch("phase7_common.asyncio.sleep", new=AsyncMock()):
            rows = await p7.genie(session, tools, "c" * 32, p7.SALES_QUERY)
        self.assertEqual(rows[0]["region"], "West")
        self.assertEqual(session.call_tool.await_count, 2)
        session.call_tool.side_effect = [result({"status": "FAILED"})]
        with self.assertRaises(RuntimeError):
            await p7.genie(session, tools, "c" * 32, p7.SALES_QUERY)


if __name__ == "__main__":
    unittest.main()
