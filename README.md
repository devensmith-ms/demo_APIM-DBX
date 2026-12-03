# Advantage MCP demo

This demo puts a private Azure Databricks workspace behind a single Azure API Management route. It is designed to show private access, each caller's own Unity Catalog permissions, and new Databricks tools working without new gateway operations. Phase 1 infrastructure, Bastion and the private jumpbox are deployed; automated network, guest and Entra checks pass. Only the user's real Bastion browser sign-in and Edge check remain before Phase 1 is complete. Databricks and APIM are not deployed. See the [build log](docs/BUILD_LOG.md).

Deployment `advmcp-phase1-network-only` succeeded after the user's go. The approved endpoint `pe-advmcp-kv` is **10.41.2.4**, with matching private DNS. The [vault endpoint](https://kv-advmcp-hkdmtj6s.vault.azure.net/) still has Disabled public access. Access repair `advmcp-phase1-access-repair-only` succeeded; the guest privately read the saved password to initialize its local account, without changing the vault secret or returning its value to this laptop.

**No laptop VPN is required.** Open [vm-advmcp-jump in Azure portal](https://portal.azure.com/#resource/subscriptions/82c65f50-9b41-45fe-b9f5-7539278c0f28/resourceGroups/rg-advmcp-demo/providers/Microsoft.Compute/virtualMachines/vm-advmcp-jump/overview), select **Connect > Bastion > Microsoft Entra ID (Preview)** and sign in with the approved demo-tenant operator account. Verify that the desktop and Edge open. Do not select local-password authentication or retrieve the Key Vault secret. Windows browser Entra RDP is public preview; MFA/Conditional Access still apply. Allow portal/Bastion pop-ups if required.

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

### Complete access without a VPN

The [access-only entry point](infra/phase1-access.bicep) creates the planned Bastion Basic and private Windows jumpbox without reapplying existing networks or vault settings:

1. The local wrapper generates a temporary bootstrap password in process memory and passes it as a **secure** ARM parameter. It is not saved locally, output, or written to Key Vault.
2. The VM enables its system-assigned identity and AADLoginForWindows extension. Its identity gets **Key Vault Secrets User only on `jumpbox-admin-password`**, not on the whole vault.
3. After the Custom Script Extension installs tools, a managed guest Run Command verifies private DNS, retrieves the existing password via Private Link, and sets the new VM's local `advadmin` account to that saved password. No password/token is printed, persisted as a script parameter, or returned to the laptop. The vault secret is unchanged. Initialization failure fails deployment.
4. The operator gets **Virtual Machine Administrator Login at this VM only**. In the Azure portal use **VM > Connect > Bastion > Microsoft Entra ID (Preview)**. Your browser uses public HTTPS to Bastion; Bastion reaches the VM privately. You do not need the local VM password.

```powershell
.\scripts\Invoke-Phase1.ps1 -AccessOnly
# After what-if review and explicit go, including the preview and two scoped roles:
.\scripts\Invoke-Phase1.ps1 -AccessOnly -Mode Deploy -Approve
```

The wrapper does not run its laptop data-plane connectivity check for this path. It checks private endpoint readiness through ARM, discovers the operator in the confirmed tenant, and passes only non-secret vault/IP inputs to the guest. The standalone private client check remains useful **inside** a connected VM, not as a requirement for this laptop.

This is an **initial-create-only** path. The jumpbox now exists, so do not rerun it. It stops before deployment rather than assigning a new temporary password. The reviewed repair path is `-AccessOnly -RepairAccess`: it has no password input and can update only the named tools/initialization resources and approved scoped roles, not the VM, NIC, disk, Bastion or vault. Review its what-if and obtain go before any further use; it is not a routine password reset. Existing network-only and connected-runner full-phase paths remain available but are not the no-VPN bootstrap path.

The Entra browser RDP feature is preview and requires a supported tenant user, the VM extension/login role, and tenant device-registration/Conditional Access policies that permit sign-in. No tenant-wide permission, automatic admin consent or policy exception is added. A real user browser login and Edge check remain required before Phase 1 is complete. Bastion/allocated VM/disk billing starts on deployment, in addition to the existing NAT/Private Link/DNS costs.

Automated checks verified VM private IP `10.40.1.4` with no public IP, Bastion Basic readiness, exact role scopes, successful private credential initialization, Entra join/device authentication, installed tools, outbound Entra/ARM HTTPS and an RDP listener. The wrapper merges required tags onto the VM-created OS disk without replacing existing tags. The verifier leaves the policy-owned `MDE.Windows` extension untouched rather than requiring it to have our application tags. VM, Bastion, disk and existing network charges now apply.

### Deploy networking and Key Vault Private Link

The [credential-free continuation](infra/phase1-network.bicep) reuses the network module without deploying Bastion. It finishes the APIM NSG fix, hub VNet, subnets, peering and Databricks private DNS links, and adds [Key Vault Private Link](infra/modules/key-vault-private-link.bicep). It does not inspect a token, generate/read a password, change vault settings, assign roles or create a VM. Azure CLI authenticates normally for ARM operations. Azure creates connection-approval metadata on the existing vault as part of Private Link. Existing spoke and NAT resources are referenced, not reapplied; existing resources are preserved in **incremental** mode.

The demo group, workspace, spoke, both NAT Gateways and exactly one vault must already exist. The wrapper discovers the vault name from scoped ARM inventory and passes it only as a non-secret parameter.

```powershell
.\scripts\Invoke-Phase1.ps1 -NetworkingOnly
# Only after reviewing what-if and receiving a fresh networking-only deployment go:
.\scripts\Invoke-Phase1.ps1 -NetworkingOnly -Mode Deploy -Approve
```

The wrapper saves a separate ignored `.azure\<environment>\phase1-network-whatif.json` and rejects deletion, out-of-group writes, non-network writes (including vault/secret resources), and unresolved writes. It allows the private endpoint and DNS zone group. This path uses resource-group-scoped Azure CLI deployment, not full `azd provision`; it avoids credential-dependent hooks. Deployment runs the shared verifier with `-NetworkingOnly` and does **not** mark Phase 1 complete. No Phase 2 resources are included.

Private Link uses `pe-advmcp-kv` in `snet-dbx-pe`, targets the vault's `vault` group, and attaches `privatelink.vaultcore.azure.net`. Both VNets have registration-disabled links. The DNS zone group manages the vault A record. Existing NSG HTTPS allowances permit the planned jumpbox subnet; RBAC still controls secret access. No public IP or new role is added. Private endpoint hourly/data-processing and DNS charges are additional.

### Direct private-client diagnostics (not a laptop prerequisite)

The endpoint and DNS links **do not connect this laptop to Azure**, and they do not need to. Once the jumpbox exists, it is the private client. A separately connected runner is an alternative, not a requirement. No VPN, hosts-file workaround or broadened subnet NSG is introduced.

From that connected machine, sign in as the authorized operator, configure the same ignored azd environment, and run:

```powershell
# Load non-secret environment values into the current process.
$values = azd env get-values --environment advmcp --output json | ConvertFrom-Json -AsHashtable
foreach ($key in @('AZURE_ENV_NAME', 'AZURE_SUBSCRIPTION_ID', 'AZURE_TENANT_ID', 'AZURE_LOCATION', 'PREFIX', 'OWNER_TAG')) {
    [Environment]::SetEnvironmentVariable($key, $values[$key])
}
.\scripts\Test-KeyVaultPrivateLink.ps1 -VaultName <demo-vault-name> -CheckClientAccess
```

The [private-link verifier](scripts/Test-KeyVaultPrivateLink.ps1) checks ARM approval, exact vault/subnet, endpoint NIC IP, A-record agreement, zone group, both DNS links, Disabled public access and RBAC. `-CheckClientAccess` additionally requires client DNS to return only that endpoint IP and an HTTPS unauthenticated 401 challenge, without reading a secret. It is expected to fail on an unconnected laptop. The legacy full Phase 1 path runs it before a saved-password read; **use `-AccessOnly` instead for the no-VPN bootstrap**.

### Network and access

- Hub `10.40.0.0/16`: APIM `10.40.0.0/24`, jumpbox `10.40.1.0/24`, Bastion `10.40.2.0/26`.
- Spoke `10.41.0.0/16`: Databricks host `10.41.0.0/24`, container `10.41.1.0/24`, private endpoints `10.41.2.0/24`.
- The jumpbox is `10.40.1.4`, has no public IP, and allows inbound RDP only from the Bastion subnet. Public IPs belong only to Bastion and the two outbound-only NAT Gateways. NAT adds approximately $66/month before public IPs and data processing; it is not a firewall.
- The APIM subnet has the documented classic VNet NSG rules and a Storage service endpoint. APIM's own network egress will be validated with its tier in Phase 5; no NAT is attached to that subnet.
- The Databricks subnets share a workspace-specific NSG and are delegated to Databricks. The service installs and owns its required rules in Phase 2; Phase 1 deliberately does not counterfeit or take ownership of service-managed rules.
- Key Vault uses RBAC, soft delete, seven-day purge protection and audit diagnostics. Both policy and Bicep keep its public endpoint **Disabled**. The full-phase template uses default-deny network ACLs with no trusted-services bypass. Only the operator gets Secrets User; the APIM identity gets no secret permissions.
- Log Analytics retains logs for 30 days, with a 1 GB/day ingestion cap. Reaching the cap can stop ingestion; this is not a spending guarantee. Bastion audit logs and Key Vault audit/metrics go to the workspace. VM boot diagnostics use managed storage.

### Verification

Run local guard tests with `.\tests\Test-Phase1Local.ps1`. To also verify the Windows extension command-size limit, first build with `az bicep build --file .\infra\main.bicep --outfile .\.azure\phase1-template.json`, then run `.\tests\Test-Phase1Local.ps1 -TemplatePath .\.azure\phase1-template.json`. The postprovision hook checks tags, private VM addressing, peering, DNS links, Bastion/extension readiness, and runs tool/outbound checks in the guest without logging tokens. It does not configure later phases.

To complete Phase 1, use the Azure portal to open **vm-advmcp-jump > Connect > Bastion**, authenticate as `advadmin` using the Key Vault secret `jumpbox-admin-password`, and verify Edge in a real browser RDP session. Retrieve the password through the portal for use in the Bastion password field; never copy it into chat or a tracked file. Record that manual result separately; ARM readiness is not proof of interactive RDP.

The Windows Custom Script Extension starts under Windows PowerShell, so [the installer](scripts/Install-JumpboxTools.ps1) has a minimal 5.1-compatible bootstrap that installs and re-enters PowerShell 7. It installs Azure CLI, Python 3.14.3, Databricks CLI 1.29.0 and Edge if missing. Microsoft/Python installers require valid publisher signatures; the Databricks archive has a pinned SHA-256. Installer failures stop provisioning. Guest version and outbound results are saved in `C:\ProgramData\AdvantageMcp\verification.json`. Installer packages are removed after success.
