# Azure Monitor Alert: Reservation Expiry (30 Days)

## Description
Sends an alert when a reservation is due to expire within 30 days, allowing time for review and renewal.

## Query
Uses Azure Log Analytics to search the `AzureReservation` table:
```kusto
AzureReservation
| where Properties.SkuName != "" and Properties.ExpiryDateTime > now() and Properties.ExpiryDateTime < now() + 30d
```

## Notification
- Email notification via Action Group

## Use Case
Prevent reservation lapses and ensure consistent cost optimization.
