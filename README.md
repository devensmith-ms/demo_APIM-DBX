# Advantage MCP demo

This demo puts a private Azure Databricks workspace behind a single Azure API Management route. It is designed to show private access, each caller's own Unity Catalog permissions, and new Databricks tools working without new gateway operations. Phase 0 is preflight; nothing is deployed yet.

- [Demo specification](docs/advantage-mcp-demo-copilot-prompt.md)
- [Deployment plan](.azure/deployment-plan.md)
- [Build log](docs/BUILD_LOG.md)

The demo uses classic APIM Developer in external VNet mode so demo clients can reach the gateway. Developer has no production SLA. For production, evaluate Premium or Premium v2 with private gateway access and, if public ingress is needed, Application Gateway WAF. Verify feature and network parity for the chosen tier.
