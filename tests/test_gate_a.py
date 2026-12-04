import base64
import json
import time
import unittest

import httpx

import gate_a
import gate5


class IdentityTests(unittest.TestCase):
    def token(self, **overrides):
        claims = {
            "tid": "demo-tenant", "aud": gate_a.DBX_RESOURCE,
            "upn": "west@example.invalid", "oid": "test-user", "exp": int(time.time()) + 600,
        }
        claims.update(overrides)
        payload = base64.urlsafe_b64encode(json.dumps(claims).encode()).decode().rstrip("=")
        return "header." + payload + ".signature"

    def test_identity_rejects_operator_wrong_audience_and_expired_tokens(self):
        gate_a.validate_identity(self.token(), "west@example.invalid", "demo-tenant")
        for token in (
            self.token(upn="operator@example.invalid"),
            self.token(aud="gateway-audience"),
            self.token(tid="other-tenant"),
            self.token(exp=1),
        ):
            with self.assertRaises(ValueError):
                gate_a.validate_identity(token, "west@example.invalid", "demo-tenant")

    def test_redaction_removes_bearer_and_user_values(self):
        text = gate_a.redact("Bearer sensitive-token west@example.invalid", "sensitive-token")
        self.assertNotIn("sensitive-token", text)
        self.assertNotIn("west@example.invalid", text)

    def test_gateway_audience_requires_explicit_opt_in_not_a_direct_gate_fallback(self):
        token = self.token(aud="gateway-app")
        with self.assertRaises(ValueError):
            gate_a.validate_identity(token, "west@example.invalid", "demo-tenant")
        gate_a.validate_identity(token, "west@example.invalid", "demo-tenant", audience="gateway-app")

    def test_gateway_summary_checks_actual_user_a_results(self):
        summary = {"region": "West", "row_count": 12500, "total_sales": "3305949.12"}
        def endpoint():
            return {"tools_call": {"result_excerpt": json.dumps({"structuredContent": {"rows": [[json.dumps(summary)]]}})}}
        gate5.verify_west_summary(endpoint())
        summary["region"] = "East"
        with self.assertRaises(ValueError):
            gate5.verify_west_summary(endpoint())


class ProtocolTests(unittest.IsolatedAsyncioTestCase):
    async def test_sdk_performs_initialize_discovery_and_known_tool_call(self):
        methods = []

        def handler(request):
            self.assertEqual(request.headers["authorization"], "Bearer fixture-token")
            if request.method == "GET":
                return httpx.Response(405)
            if request.method == "DELETE":
                return httpx.Response(200)
            message = json.loads(request.content)
            method = message["method"]
            methods.append(method)
            if method == "notifications/initialized":
                return httpx.Response(202)
            if method == "initialize":
                result = {
                    "protocolVersion": message["params"]["protocolVersion"],
                    "capabilities": {"tools": {}}, "serverInfo": {"name": "local-fixture", "version": "1"},
                }
            elif method == "tools/list":
                result = {"tools": [{
                    "name": "adv_mcp_demo__sales__sales_summary",
                    "inputSchema": {"type": "object", "properties": {"region": {"type": "string"}}, "required": ["region"]},
                }]}
            elif method == "tools/call":
                self.assertEqual(message["params"]["arguments"], {"region": "West"})
                result = {"content": [{"type": "text", "text": '{"region":"West","row_count":12500}'}], "isError": False}
            else:
                raise AssertionError(f"Unexpected protocol method {method}")
            return httpx.Response(200, json={"jsonrpc": "2.0", "id": message["id"], "result": result})

        report = {}
        await gate_a.exercise_endpoint(
            "https://fixture.invalid/mcp", "fixture-token", "functions", "", report,
            transport=httpx.MockTransport(handler),
        )
        self.assertEqual(methods, ["initialize", "notifications/initialized", "tools/list", "tools/call"])
        self.assertTrue(report["initialize"]["passed"])
        self.assertTrue(report["tools_call"]["passed"])

    async def test_http_rejection_is_recorded_redacted_and_not_retried_with_another_auth(self):
        requests = []

        def handler(request):
            requests.append(request)
            return httpx.Response(
                401, headers={"www-authenticate": 'Bearer error="invalid_token"'},
                text='{"error":"rejected","echo":"fixture-token","user":"west@example.invalid"}',
            )

        report = {}
        with self.assertRaises(Exception):
            await gate_a.exercise_endpoint(
                "https://fixture.invalid/mcp", "fixture-token", "functions", "", report,
                transport=httpx.MockTransport(handler),
            )
        self.assertEqual(report["http_error"]["status"], 401)
        self.assertIn('error="invalid_token"', report["http_error"]["www_authenticate"])
        self.assertNotIn("fixture-token", json.dumps(report))
        self.assertNotIn("west@example.invalid", json.dumps(report))
        self.assertNotIn("tools_call", report)
        self.assertTrue(all(request.headers["authorization"] == "Bearer fixture-token" for request in requests))


if __name__ == "__main__":
    unittest.main()
