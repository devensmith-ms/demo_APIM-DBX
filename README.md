# Advantage MCP demo

This demo puts a private Azure Databricks workspace behind a single Azure API Management route. It is designed to show private access, each caller's own Unity Catalog permissions, and new Databricks tools working without new gateway operations. Phase 1 is partially provisioned and blocked on Key Vault networking; see the [build log](docs/BUILD_LOG.md). Databricks, APIM, Bastion and the jumpbox are not deployed.

- [Demo specification](docs/advantage-mcp-demo-copilot-prompt.md)
- [Deployment plan](.azure/deployment-plan.md)
- [Build log](docs/BUILD_LOG.md)

The demo uses classic APIM Developer in external VNet mode so demo clients can reach the gateway. Developer has no production SLA. For production, evaluate Premium or Premium v2 with private gateway access and, if public ingress is needed, Application Gateway WAF. Verify feature and network parity for the chosen tier.

## Phase 1 foundation

The infrastructure-only [azd project](azure.yaml) uses pinned Azure Verified Modules, [Bicep](infra/main.bicep) and [environment-backed parameters](infra/main.bicepparam). It creates only the demo resource group, monitoring, RBAC Key Vault, APIM managed identity, hub/spoke networks, two NAT Gateways, private DNS links, Bastion Basic and a private Windows jumpbox. Databricks and APIM instances are **not** created by this phase or its hooks.

PowerShell 7, Azure CLI with Bicep, and azd are required locally. Create the local environment once, using the subscription and tenant confirmed in the deployment plan:

```powershell
azd env new advmcp --subscription <subscription-id> --location eastus --no-prompt
azd env set AZURE_TENANT_ID <tenant-id>
azd env set PREFIX advmcp
azd env set OWNER_TAG <owner-tag>
.\scripts\Invoke-Phase1.ps1
```

The default mode is **what-if only**. Review the ignored `.azure\<environment>\phase1-whatif.json` and obtain a fresh deployment `go` before running:

```powershell
.\scripts\Invoke-Phase1.ps1 -Mode Deploy -Approve
```

The wrapper verifies the subscription and tenant without changing the Azure CLI default. It generates the jumpbox password in process memory, passes it through secure ARM parameters, and stores it in Key Vault only. Redeployments reuse the saved password, rather than silently rotating it. Do not use shell transcription or debug logging during provisioning or password retrieval. Direct `azd up` / `azd provision` is blocked by the preprovision hook unless called by the approved wrapper.

**Current recovery gate:** The vault is live with public network access disabled despite the template's explicit `Enabled`. Approved CLI and ARM restore attempts did not persist the requested setting. Both retry and what-if stop before reading the unreachable saved password. Do not bypass this guard or generate a replacement password. Investigate the vault/provider behavior with the Azure administrator before another approved retry; a private access design would require separate approval. The two deployed NAT Gateways and their public IPs continue to incur charges.

### Network and access

- Hub `10.40.0.0/16`: APIM `10.40.0.0/24`, jumpbox `10.40.1.0/24`, Bastion `10.40.2.0/26`.
- Spoke `10.41.0.0/16`: Databricks host `10.41.0.0/24`, container `10.41.1.0/24`, private endpoints `10.41.2.0/24`.
- The jumpbox is `10.40.1.4`, has no public IP, and allows inbound RDP only from the Bastion subnet. Public IPs belong only to Bastion and the two outbound-only NAT Gateways. NAT adds approximately $66/month before public IPs and data processing; it is not a firewall.
- The APIM subnet has the documented classic VNet NSG rules and a Storage service endpoint. APIM's own network egress will be validated with its tier in Phase 5; no NAT is attached to that subnet.
- The Databricks subnets share a workspace-specific NSG and are delegated to Databricks. The service installs and owns its required rules in Phase 2; Phase 1 deliberately does not counterfeit or take ownership of service-managed rules.
- Key Vault uses RBAC, soft delete, seven-day purge protection and audit diagnostics. Its public endpoint is enabled for operator password retrieval (unlike the planned private Databricks workspace). Only the operator gets Secrets User; the APIM identity gets no secret permissions.
- Log Analytics retains logs for 30 days, with a 1 GB/day ingestion cap. Reaching the cap can stop ingestion; this is not a spending guarantee. Bastion audit logs and Key Vault audit/metrics go to the workspace. VM boot diagnostics use managed storage.

### Verification

Run local guard tests with `.\tests\Test-Phase1Local.ps1`. To also verify the Windows extension command-size limit, first build with `az bicep build --file .\infra\main.bicep --outfile .\.azure\phase1-template.json`, then run `.\tests\Test-Phase1Local.ps1 -TemplatePath .\.azure\phase1-template.json`. The postprovision hook checks tags, private VM addressing, peering, DNS links, Bastion/extension readiness, and runs tool/outbound checks in the guest without logging tokens. It does not configure later phases.

To complete Phase 1, use the Azure portal to open **vm-advmcp-jump > Connect > Bastion**, authenticate as `advadmin` using the Key Vault secret `jumpbox-admin-password`, and verify Edge in a real browser RDP session. Retrieve the password through the portal for use in the Bastion password field; never copy it into chat or a tracked file. Record that manual result separately; ARM readiness is not proof of interactive RDP.

The Windows Custom Script Extension starts under Windows PowerShell, so [the installer](scripts/Install-JumpboxTools.ps1) has a minimal 5.1-compatible bootstrap that installs and re-enters PowerShell 7. It installs Azure CLI, Python 3.14.3, Databricks CLI 1.29.0 and Edge if missing. Microsoft/Python installers require valid publisher signatures; the Databricks archive has a pinned SHA-256. Installer failures stop provisioning. Guest version and outbound results are saved in `C:\ProgramData\AdvantageMcp\verification.json`. Installer packages are removed after success.
