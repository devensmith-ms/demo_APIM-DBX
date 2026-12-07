"""Focused discovery validation and fallback token-handling regressions."""

from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
import os
import subprocess
import unittest
from unittest.mock import patch

import httpx

from phase8_clients import GATEWAY, METADATA, ORIGIN, copy_token, main, metadata_url, probe, validate_challenge, validate_metadata

CONFIG = {"tenant": "90c138d3-4b61-4f68-8edd-6af0424b2569", "gateway_app": "7cf24418-5c51-4056-9484-537cf3d1a01a", "space_id": "1" * 32}


def metadata(resource):
    return {
        "resource": resource,
        "authorization_servers": [f"https://login.microsoftonline.com/{CONFIG['tenant']}/v2.0"],
        "scopes_supported": [f"api://{CONFIG['gateway_app']}/mcp.access"],
        "bearer_methods_supported": ["header"],
    }


class DiscoveryTests(unittest.TestCase):
    def test_invalid_environment_is_rejected_before_credentials_network_or_report_write(self):
        with patch("sys.argv", ["phase8_clients.py", "--environment", "..\\outside"]), redirect_stderr(StringIO()), patch("phase8_clients.load_config") as load, patch("phase8_clients.probe"), patch("phase8_clients.Path.write_text") as write:
            with self.assertRaises(SystemExit) as error:
                main()
            self.assertEqual(error.exception.code, 2)
            load.assert_not_called()
            write.assert_not_called()

    def test_exact_resource_and_authority_are_required(self):
        resource = GATEWAY + "/functions/adv_mcp_demo/sales"
        for changed in (
            {"resource": GATEWAY},
            {"authorization_servers": ["https://example.invalid"]},
            {"scopes_supported": ["openid"]},
            {"bearer_methods_supported": ["query"]},
        ):
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                validate_metadata(resource, {**metadata(resource), **changed}, CONFIG)
        for resource in ("https://example.invalid/dbx-mcp/sql", ORIGIN + "/echo", GATEWAY + "/sql#fragment"):
            with self.subTest(resource=resource), self.assertRaises(ValueError):
                metadata_url(resource)

    def test_challenge_cannot_substitute_root_for_endpoint_metadata(self):
        resource = GATEWAY + "/sql"
        response = httpx.Response(401, headers={"WWW-Authenticate": f'Bearer resource_metadata="{METADATA}", scope="api://{CONFIG["gateway_app"]}/mcp.access"'})
        with self.assertRaisesRegex(ValueError, "exact metadata"):
            validate_challenge(resource, response, CONFIG)

    def test_probe_verifies_root_routes_errors_and_oidc_without_credentials(self):
        def respond(request):
            self.assertNotIn("Bearer ey", request.headers.get("Authorization", ""))
            url = str(request.url)
            if request.url.host == "login.microsoftonline.com":
                return httpx.Response(200, json={"issuer": f"https://login.microsoftonline.com/{CONFIG['tenant']}/v2.0"})
            if url == METADATA + "/unrelated-api" or request.method == "POST" and url == METADATA:
                return httpx.Response(404)
            if url.startswith(METADATA):
                return httpx.Response(200, json=metadata(ORIGIN + url.removeprefix(METADATA)))
            return httpx.Response(401, headers={"WWW-Authenticate": f'Bearer resource_metadata="{metadata_url(url)}", scope="api://{CONFIG["gateway_app"]}/mcp.access"'})
        result = probe(CONFIG, httpx.MockTransport(respond))
        self.assertTrue(result["passed"])
        self.assertFalse(result["actual_client_sign_in_proven"])

    @unittest.skipUnless(os.name == "nt", "Windows clipboard helper")
    def test_fallback_token_is_sent_only_on_stdin(self):
        output = StringIO()
        with redirect_stdout(output), patch("phase8_clients.device_token", return_value="sensitive-token"), patch("phase8_clients.subprocess.run", return_value=subprocess.CompletedProcess([], 0)) as run:
            copy_token(CONFIG, "B")
            args, kwargs = run.call_args
            self.assertNotIn("sensitive-token", " ".join(args[0]))
            self.assertEqual(kwargs["input"], "sensitive-token")
        self.assertNotIn("sensitive-token", output.getvalue())
        with patch("phase8_clients.device_token", return_value="sensitive-token"), patch("phase8_clients.subprocess.run", return_value=subprocess.CompletedProcess([], 1)):
            with self.assertRaisesRegex(RuntimeError, "Clipboard copy failed"):
                copy_token(CONFIG, "A")


if __name__ == "__main__":
    unittest.main()
