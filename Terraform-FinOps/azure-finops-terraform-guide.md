# Azure FinOps Monitoring with Terraform - Implementation Guide

This document provides a comprehensive overview of the Terraform code for setting up Azure FinOps monitoring infrastructure.

## Overview

This Terraform project creates a comprehensive Azure FinOps monitoring solution that includes:

- Cost collection automation
- Budget alerts at multiple levels (subscription, resource group, management group)
- Anomaly detection alerts
- Resource optimization recommendations
- Cost reporting dashboards
- RBAC for FinOps teams
- Cost management policies

## Prerequisites

- Terraform 1.0.0+
- Azure subscription
- Azure CLI or appropriate service principal configured
- Appropriate permissions to create resources and assign roles

## Setup and Configuration

### 1. Initialize the Project

```bash
terraform init
```

### 2. Configure Variables

Create a `terraform.tfvars` file based on the provided `terraform-variables.tf`. Customize values according to your environment.

Key variables to configure:
- `location`: Azure region for resource deployment
- `resource_group_name`: Resource group for FinOps monitoring components
- `log_analytics_workspace_name`: Existing or new Log Analytics workspace
- `alert_email_addresses`: Team emails for notifications
- `monthly_budget_amount`: Budget thresholds

### 3. Review and Plan

```bash
terraform plan -out=finops.tfplan
```

### 4. Apply the Configuration

```bash
terraform apply finops.tfplan
```

## Components and Functionality

### Cost Data Collection

The solution collects detailed cost data using an Azure Automation runbook that runs daily. It stores this data in Log Analytics for analysis.

**Key files:**
- `cost-data-collector.tf`

### Budget Monitoring

Multiple budget configurations at different levels:
- Subscription budgets with multiple thresholds (50%, 80%, 100%)
- Resource group specific budgets
- Management group (organization-wide) budgets

**Key files:**
- `budgets.tf`

### Alert Action Groups

Notification groups for different severity levels:
- Standard alerts: Email, Teams channel
- Critical alerts: Leadership emails, SMS

**Key files:**
- `action-groups.tf`

### Cost Optimization

Automated detection of cost optimization opportunities:
- VM rightsizing recommendations
- Unused resource identification
- Anomaly detection using machine learning

**Key files:**
- `resource-optimization.tf`
- `advanced-anomaly-detection.tf`
- `cost-optimization-alerts.tf`

### Governance and Policies

Azure Policies that enforce cost management best practices:
- Required cost center tags
- VM size restrictions

**Key files:**
- `finops-policies.tf`

### RBAC Configuration

Custom roles for FinOps operations:
- FinOps Contributor: View cost data and manage tags
- FinOps Administrator: Full cost management capabilities

**Key files:**
- `rbac-setup.tf`

### Visual Reporting

Azure Portal dashboard for visualizing key cost metrics:
- Daily cost trends
- Cost by service/resource group
- Expiring reservations
- Optimization opportunities

**Key files:**
- `finops-dashboard.tf`

## Fixes Applied

1. **Backend Configuration**: Added proper backend configuration for state management
2. **Variable References**: Fixed variable references in the dashboards and alerts
3. **Resource Dependencies**: Ensured proper resource dependencies are defined
4. **Query Syntax**: Fixed Log Analytics query syntax in several alerts
5. **Interpolation**: Updated string interpolation to use proper Terraform syntax
6. **Action Groups**: Corrected action group references in alerts

## Maintenance and Operations

### Adding New Alerts

To add new cost alerts:
1. Define alert parameters in `terraform-variables.tf`
2. Create alert resource in appropriate `.tf` file
3. Reference the action group for notifications

### Updating Budgets

Modify budget thresholds in `terraform-variables.tf` and run:
```bash
terraform plan -target=azurerm_consumption_budget_subscription.monthly_budget
terraform apply
```

### Adding Team Members

To add new team members to alerts:
1. Update email lists in `terraform-variables.tf`
2. Run terraform apply to update action groups

## Architecture Diagram

```
┌────────────────────┐     ┌──────────────────────┐     ┌─────────────────────┐
│                    │     │                      │     │                     │
│   Azure Activity   │────▶│   Log Analytics      │◀────│   Cost Management   │
│       Logs         │     │     Workspace        │     │        API          │
│                    │     │                      │     │                     │
└────────────────────┘     └──────────┬───────────┘     └─────────────────────┘
                                      │
                                      ▼
                           ┌──────────────────────┐
                           │                      │
                           │  Azure Automation    │
                           │    (Cost Data        │
                           │     Collection)      │
                           │                      │
                           └──────────┬───────────┘
                                      │
                                      ▼
┌─────────────────┐       ┌──────────────────────┐      ┌─────────────────────┐
│                 │       │                      │      │                     │
│  Azure Policies │◀──────│    FinOps Alerts     │─────▶│  Action Groups      │
│  (Governance)   │       │                      │      │  (Notifications)    │
│                 │       └──────────┬───────────┘      │                     │
└─────────────────┘                  │                  └─────────────────────┘
                                     │
                                     ▼
                          ┌───────────────────────┐
                          │                       │
                          │   Azure Dashboard     │
                          │    (Reporting)        │
                          │                       │
                          └───────────────────────┘
```

## Advanced Configuration

### Custom Role Creation

You can extend the custom roles in `rbac-setup.tf` by adding more permissions:

```terraform
permissions {
  actions = [
    "Microsoft.Consumption/*/read",
    # Add additional permissions here
  ]
}
```

### Custom Queries

Modify the KQL queries in alert files to customize detection logic for:
- Cost anomalies
- Resource optimization
- Budget forecasting

## Troubleshooting

### Common Issues

1. **Log Analytics Permission Issues**
   - Verify managed identity has proper permissions
   - Check Log Analytics contributor access

2. **Alert Notification Failures**
   - Validate webhook URLs
   - Confirm email addresses are correct
   - Check action group throttling limits

3. **Budget Alert Delays**
   - Azure budget data may have up to 8-hour lag
   - Check time zone settings in queries

4. **Dashboard Rendering Problems**
   - Verify Log Analytics has cost data
   - Check query performance and timeout settings

## Conclusion

This Terraform project provides a robust foundation for Azure cost management and FinOps practices. Regular maintenance and updates are recommended as Azure services and your organization's requirements evolve.
