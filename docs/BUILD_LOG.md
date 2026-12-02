# Advantage MCP build log

## 2026-12-01 - Phase 0: read-only preflight

**Status:** Checks recorded; `Microsoft.ApiManagement` registration and an outbound network decision are pending. No Azure resources were deployed, no directory objects were changed, and the Azure CLI default account was not switched.

**Target:** East US (`eastus`), `rg-advmcp-demo`, prefix `advmcp`, subscription `82c65f50-9b41-45fe-b9f5-7539278c0f28`, Entra tenant `90c138d3-4b61-4f68-8edd-6af0424b2569`. The group does not yet exist. Publisher, the two distinct demo UPNs, and owner tag were received; their values are not copied into this log.

| Check | Result and disposition |
| --- | --- |
| Azure CLI authentication | `az account show --subscription` returned enabled subscription `ME-MngEnvMCAP657782-devensmith-1` and the confirmed demo tenant. ARM and demo-tenant Graph reads succeeded. The CLI default is a different tenant/subscription. |
| Azure RBAC | **Owner**, inherited from the tenant root management group with no assignment condition; ARM permissions returned `actions: ["*"]`, `notActions: []`. |
| Entra app/FIC | Signed-in user is a tenant member; `allowedToCreateApps = true`. [An application owner can add a federated identity credential](https://learn.microsoft.com/en-us/entra/workload-id/workload-identity-federation-config-app-trust-managed-identity). This is a read-only entitlement check; actual app and FIC writes were not tested. |
| Entra admin consent | **Not available under the active roles found.** Active directory memberships reported Global Reader, Fabric Administrator and Purview Workload Content Administrator. Arrange an [authorized Entra approver](https://learn.microsoft.com/en-us/entra/identity/enterprise-apps/grant-admin-consent) (e.g. Cloud Application Administrator) or activate an eligible role in PIM before Phase 4. Azure Owner alone does not grant consent. |
| AzureDatabricks first-party principal | Exists and is enabled: app ID `2ff814a6-3304-4ab8-85cb-cd0e6f879c1d`, tenant service principal object ID `631465fc-1257-498d-936a-66cb3378ccc4`, enabled delegated scope `user_impersonation`. `az ad sp show` would use the wrong default tenant and does not accept `--subscription`; verified the equivalent Graph lookup using an explicitly scoped, tenant-checked token. No creation required. |
| Resource provider registration | `Microsoft.Databricks`, `Microsoft.Network`, `Microsoft.Compute`, `Microsoft.KeyVault`, `Microsoft.Insights`, `Microsoft.OperationalInsights`, and `Microsoft.ManagedIdentity` are `Registered`. `Microsoft.ApiManagement` is `NotRegistered`; register only that provider in the target subscription after approval. |
| East US service availability | [Databricks serverless SQL](https://learn.microsoft.com/en-us/azure/databricks/resources/feature-region-support#serverless-availability) is listed in East US. [Genie Agent MCP](https://learn.microsoft.com/en-us/azure/databricks/agents/mcp-tools/genie-agent), [UC functions MCP](https://learn.microsoft.com/en-us/azure/databricks/agents/mcp-tools/uc-functions) and workspace SQL MCP are documented, with managed MCP availability to verify on the new workspace (preview + Unity Catalog). ARM lists the APIM service in East US; East US has a Developer Unit retail meter and [Developer supports external VNet injection](https://learn.microsoft.com/en-us/azure/api-management/api-management-using-with-vnet). Subscription-level APIM validation remains pending registration and Phase 5 what-if. |
| Jumpbox quota and VM SKU | East US regional vCPUs `0/100` used; `Standard_D2s_v5` returned `NotAvailableForSubscription` despite its open quota. Proposed `Standard_E2as_v4` (2 vCPU/16 GiB) has no reported SKU restriction and family vCPUs `0/50` used. ARM resolved Windows Server `2022-datacenter-g2` to x64 Gen2 image `20348.5773.261025`. Recheck during Phase 1 what-if; quota does not reserve capacity. |
| Local tooling | Azure CLI `2.94.0`, azd `1.40.0`, Azure CLI Bicep `0.46.1`, PowerShell `7.6.10`, Python `3.14.3`. Databricks CLI is not on `PATH`; install before Phase 3 using [the Windows instructions](https://learn.microsoft.com/en-us/azure/databricks/dev-tools/cli/install) (WinGet is available). No machine-wide install was made. |

### Cost and elapsed time

Indicative USD retail rates, not a billing quote: APIM Developer `$0.0658/hour` (~`$48/month`) and Bastion Basic `$0.19/hour` (~`$139/month`), at 730 hours. The candidate Windows jumpbox is `$0.218/hour` while allocated; disk costs continue after VM deallocation. If approved, two [Standard NAT Gateways](https://azure.microsoft.com/en-us/pricing/details/azure-nat-gateway/) add about `$66/month` before per-GB charges and public IPs. Databricks serverless SQL/Genie and UC function compute, storage, private endpoints/DNS, public IPs, and log ingestion are additional. Deallocating the VM and stopping the warehouse does not stop the fixed networking and APIM costs.

Allow **30-60 minutes** for APIM Developer with VNet injection, **15-35 minutes each** for the foundation and workspace, plus content, consent, and validation time. Full phase breakdown and gates are in the [deployment plan](../.azure/deployment-plan.md).

### Next gates

1. Phase 0: approve the subscription-scoped `Microsoft.ApiManagement` registration. No APIM instance is created by registering the provider.
2. Before Phase 1: approve or specify explicit outbound networking. [Azure private subnets](https://learn.microsoft.com/en-us/azure/virtual-network/ip-services/default-outbound-access) need explicit egress for the jumpbox, and [Databricks VNet injection](https://learn.microsoft.com/en-us/azure/databricks/security/network/classic/vnet-inject) also requires explicit egress. The proposal keeps inbound access private and adds one outbound-only NAT Gateway per VNet.
3. Before Phase 3/4: install the Databricks CLI, validate the workspace preview, and arrange the Entra approver. Keep Gate A as an actual Entra user test: the published UC function MCP endpoint includes `{function_name}` and does not establish support for the schema-only route or the requested bearer token.
