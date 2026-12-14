import logging
import requests

# Set up basic configuration for logging
logging.basicConfig(level=logging.DEBUG, format="%(asctime)s - %(levelname)s - %(message)s")

# API Endpoints and configuration
BASE_URL = "https://app.harness.io/ccm/api/"
HEADERS = {
    "Content-Type": "application/json",
    "x-api-key": "your_api_key_here",
}
ACCOUNT_IDENTIFIER = "your_account_identifier_here"

# API Endpoints
BUDGET_ENDPOINT = f"{BASE_URL}budgets"
COST_CATEGORY_ENDPOINT = f"{BASE_URL}cost-categories"
PERSPECTIVE_FOLDER_ENDPOINT = f"{BASE_URL}perspectiveFolders/{{folderId}}/perspectives"

# Fetch Cost Categories
def fetch_cost_categories():
    response = requests.get(f"{COST_CATEGORY_ENDPOINT}?accountIdentifier={ACCOUNT_IDENTIFIER}", headers=HEADERS)
    if response.status_code == 200:
        return response.json().get("data", [])
    else:
        logging.error(f"Failed to fetch cost categories: {response.text}")
        return []

# Fetch Perspectives
def fetch_perspectives(folder_id):
    url = PERSPECTIVE_FOLDER_ENDPOINT.format(folderId=folder_id)
    response = requests.get(url, headers=HEADERS)
    if response.status_code == 200:
        return response.json().get("data", [])
    else:
        logging.error(f"Failed to fetch perspectives for folder {folder_id}: {response.text}")
        return []

# Map Cost Categories to Perspectives
def map_cost_categories_to_perspectives(cost_categories, perspectives):
    mapping = {}
    for category in cost_categories:
        for perspective in perspectives:
            if category["name"] in perspective["name"]:
                mapping[category["id"]] = {
                    "perspectiveId": perspective["id"],
                    "perspectiveName": perspective["name"]
                }
    return mapping

# Create or Update Budgets
def create_or_update_budget(budgets, mapping, is_forecast=False):
    for budget in budgets:
        perspective = mapping.get(budget["HierarchyId"], {})
        json_data = {
            "name": budget["name"],
            "budgetAmount": budget["ForecastBudget"] if is_forecast else budget["PlanBudget"],
            "period": "YEARLY",
            "startTime": budget["startTime"],
            "endTime": budget["endTime"],
            "perspectiveId": perspective.get("perspectiveId"),
            "perspectiveName": perspective.get("perspectiveName"),
            "budgetMonthlyBreakdown": budget.get("budgetMonthlyBreakdown"),
            "type": "SPECIFIED_AMOUNT",
            "growthRate": budget.get("growthRate", 0.0)
        }
        if is_forecast:
            url = f"{BUDGET_ENDPOINT}/{budget['id']}"
            response = requests.put(url, headers=HEADERS, json=json_data)
        else:
            response = requests.post(BUDGET_ENDPOINT, headers=HEADERS, json=json_data)

        if response.status_code in [200, 201, 204]:
            logging.info(f"Budget processed successfully for hierarchy: {budget['HierarchyId']}")
        else:
            logging.error(f"Failed to process budget for hierarchy {budget['HierarchyId']}: {response.text}")

# Main Function
def main():
    logging.info("Starting budget processing")

    # Fetch Cost Categories and Perspectives
    cost_categories = fetch_cost_categories()
    perspectives = fetch_perspectives("folder_id_here")  # Replace with actual folder ID
    mapping = map_cost_categories_to_perspectives(cost_categories, perspectives)

    # Example budgets to process
    budgets = [
        {
            "id": "INSERT_ID_HERE",
            "name": "Example App - 2025 Yearly Plan",
            "HierarchyId": "Manager_1",
            "PlanBudget": 100000.00,
            "ForecastBudget": 90000.00,
            "startTime": 1735689600000,
            "endTime": 1767225600000,
            "budgetMonthlyBreakdown": {
                "budgetBreakdown": "MONTHLY",
                "budgetMonthlyAmount": [
                    {"time": 1704067200000, "value": 8000.00},
                    {"time": 1706745600000, "value": 8200.00}
                ]
            }
        }
    ]

    # Process Plan Budgets
    create_or_update_budget(budgets, mapping, is_forecast=False)

    # Process Forecast Budgets
    create_or_update_budget(budgets, mapping, is_forecast=True)

if __name__ == "__main__":
    main()
