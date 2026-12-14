# FinOps-Scripts-Azure

Scripts and tooling for Azure FinOps: finding waste, rightsizing, tag compliance, and Harness CCM automation.

| Folder | What it contains |
|---|---|
| [Orphan-resources/](Orphan-resources/) | Detect orphaned Azure resources (disks, public IPs, NICs, storage) with cost estimates |
| [Re-Size-VMs/](Re-Size-VMs/) | PowerShell scripts for VM rightsizing and resize/rollback |
| [Tag-Compliance-Check-Tool/](Tag-Compliance-Check-Tool/) | Tag compliance analysis and dashboard |
| [Harness-CCM/](Harness-CCM/) | Harness CCM automation: budgets, cost categories, perspectives, connectors |
| [Azure-Monitor-Alerts/](Azure-Monitor-Alerts/) | FinOps alert descriptions (Marketplace purchases, reservation expiry) |
| [Terraform-FinOps/](Terraform-FinOps/) | Terraform-based FinOps monitoring implementation guide |

## Security

Never commit API keys, tokens, account/tenant/subscription IDs or customer data. Scripts use placeholders such as `YOUR_HARNESS_API_KEY`; supply real values through environment variables or a secrets manager.
