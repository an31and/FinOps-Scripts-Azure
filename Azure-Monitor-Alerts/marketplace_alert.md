# Azure Monitor Alert: Marketplace Purchase

## Description
This alert notifies the FinOps team via email when a Marketplace agreement or reservation order is created in the Azure tenant.

## Scope
- Tenant-wide (via subscription)
- Monitors: 
  - Microsoft.MarketplaceOrdering/agreements/write
  - Microsoft.Consumption/reservationOrders/write

## Notification
- Action Group with email receiver
- Uses Azure Monitor Activity Log alert

## Use Case
Detect unplanned Marketplace purchases or acceptance of agreements in real-time.
