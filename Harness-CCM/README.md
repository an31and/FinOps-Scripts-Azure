# Harness CCM Automation Scripts

Python scripts that automate **Harness Cloud Cost Management (CCM)** for Azure FinOps: budgets, cost categories, perspectives and connectors.

## Layout

| Folder | Script | Purpose |
|---|---|---|
| `Budgets/` | `budgets_aggregator.py` | Create/update plan and forecast budgets from a list of budget definitions |
| | `budgets_new_fix.py` | Create or update a yearly budget (with monthly breakdown) for every perspective in a folder |
| | `budgets_updated.py` | Same idea; budget amount = last-period spend + 3%. Folder ID is passed as `argv[1]` |
| `Cost-Categories/` | `level1_cost_category.py` ... `level5_cost_category.py` | Build the hierarchical cost categories (ApplicationID -> App Owners -> Executive Owners -> Business Units -> VPs) from a CSV |
| | `appci_cost_category.py` | Update the "AppCI" cost category from application records |
| | `appmanager_cost_category.py` | Update the "App Managers" cost category |
| `Perspectives/` | `add_new_perspectives_from_cost_category.py` | Create a perspective per cost target, skipping ones that already exist |
| | `perspectives_20241122.py` | Earlier version of the above (no duplicate check) |
| | `perspectives_new.py` | Create/update perspectives with per-category visualization settings (work in progress) |
| | `perspective_api_cache_keeper.py` | Calls `lastPeriodCost` for each perspective in a folder to keep the API cache warm |
| `Connectors/` | `connectors_update.py` | Enable `GOVERNANCE` on AWS CCM connectors that do not have it |

## Configuration

No credentials are stored in this repository. Before running a script, replace the placeholders or, preferably, load them from environment variables / a secrets manager:

- `YOUR_HARNESS_API_KEY` - Harness API key (personal or service-account token)
- `YOUR_ACCOUNT_IDENTIFIER` - Harness account identifier
- `FOLDER_ID_HERE`, `Cost_Category_IDs`, `Folder_IDs` - IDs from your Harness account
- `<..._COST_CATEGORY_UUID>` - cost category UUIDs from your account

Several scripts import `harness.settings` and `harness.harness_helpers` (account ID, API key, CSV path, helper functions such as `send_data` and `get_cost_category_uuid`). Those modules are **not** included; create them locally and keep them out of version control.

The cost category scripts expect a CSV whose columns are: application ID, business unit, application name, (unused), application owner, (unused), executive owner. Adjust the column indexes to match your file.

## Requirements

```bash
pip install requests
```

## Known issues

These scripts were committed as-is apart from sanitization. Notably, `perspectives_new.py` has logic problems (`PERSPECTIVES_ENDPOINT` is built as a dict but used as a string, `for`/`else` blocks misplaced) and needs fixing before use. Always test against a non-production Harness account first, since these calls create and overwrite budgets, cost categories and perspectives.
