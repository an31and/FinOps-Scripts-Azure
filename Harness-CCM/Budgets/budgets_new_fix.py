""" This does some cool stuff """

import logging
import requests

# Set up basic configuration for logging
logging.basicConfig(
    level=logging.DEBUG, format="%(asctime)s - %(levelname)s - %(message)s"
)

# Define Folder IDs
folder_ids = ["FOLDER_ID_HERE"]
ACCOUNT_IDENTIFIER = "ACCOUNT_ID_HERE"

# API Endpoints
BASE_URL = "https://app.harness.io/ccm/api/"
BUDGET_ENDPOINT = f"{BASE_URL}budgets"
PERSPECTIVES_ENDPOINT = f"{BASE_URL}perspective"
PBUDGET_ENDPOINT = f"{BASE_URL}budgets/perspectiveBudgets"

HEADERS = {
    "Content-Type": "application/json",
    "x-api-key": "API_TOKEN_HERE",
}

params = {"accountIdentifier": ACCOUNT_IDENTIFIER}


# Define the check_budget_exists function
def check_budget_exists(perspective_id):
    """Check if a budget already exists for the given Perspective ID."""
    print("Checking for budgets")
    url = f"{PBUDGET_ENDPOINT}/?accountIdentifier={ACCOUNT_IDENTIFIER}&perspectiveId={perspective_id}"
    try:
        response = requests.get(url, headers=HEADERS)
        response.raise_for_status()  # Raises an error for bad status codes
        response_data = response.json()
        if response_data["status"] == "SUCCESS" and response_data["data"]:
            budget_data = response_data["data"][0]
            uuid = budget_data.get("uuid")
            return True, uuid
    except requests.RequestException as e:
        logging.error(f"Error checking budget exists: {e}")
    return False, None


def fetch_perspectives(folder_id):
    """ Need a description """
    url = f"{BASE_URL}perspectiveFolders/{folder_id}/perspectives"
    response = requests.get(
        url, headers=HEADERS, params={"AccountIdentifier": ACCOUNT_IDENTIFIER},
        timeout=60
    )
    if response.status_code == 200:
        return response.json()["data"]
    else:
        logging.error(
            f"Failed to fetch perspectives for folder {folder_id}: {response.text}"
        )
        return []


# Function to get last period spend for a perspective
def get_last_period_spend(perspective_id):
    """ Need a description """
    url = f"{PERSPECTIVES_ENDPOINT}?accountIdentifier={ACCOUNT_IDENTIFIER}&perspectiveId={perspective_id}"
    response = requests.get(url, headers=HEADERS)
    # print(response.text)
    if response.status_code == 200:
        last_period_data = response.json()
        data = last_period_data.get("data", [{}])
        spend = data.get("totalCost")
        return spend
    else:
        return 0.0


# Function to create or update budget
def create_or_update_budget(perspective, folder_id):
    """ Need a description """
    exists, budget_uuid = check_budget_exists(perspective["id"])
    cleaned_name = perspective["name"]
    email = "finops-team@example.com"  # Simplified for demonstration

    # last_period_spend = get_last_period_spend(perspective["id"])
    # budget_amount = last_period_spend * 1.03  # Increase by 3%
    budget_amount = 100

    # https://apidocs.harness.io/tag/Cloud-Cost-Budgets#operation/updateBudget
    json_data = {
        "accountId": ACCOUNT_IDENTIFIER,
        "alertThresholds": [
            {"basedOn": "FORECASTED_COST", "emailAddresses": [email], "percentage": 100}
        ],
        "type": "SPECIFIED_AMOUNT",
        "period": "YEARLY",
        "startTime": 1704088800000,  # 1/1/2024
        "endTime": 1735624800000,    # 12/31/2024
        "scope": {"type": "PERSPECTIVE", "viewId": perspective["id"]},
        "budgetMonthlyBreakdown": {
            "budgetBreakdown": "MONTHLY",
            "budgetMonthlyAmount": [
                { "time": 1, "value": 101.00 },  # Janury, $101.00 ?
                { "time": 2, "value": 102.00 },  # February, $102.00 ?
                { "time": 3, "value": 103.00 },
                { "time": 4, "value": 104.00 },
                { "time": 5, "value": 105.00 },
                { "time": 6, "value": 106.00 },
                { "time": 7, "value": 107.00 },
                { "time": 8, "value": 108.00 },
                { "time": 9, "value": 109.00 },
                { "time": 10, "value": 110.00 },
                { "time": 11, "value": 111.00 },
                { "time": 12, "value": 112.00 }
            ],
        },
        "disableCurrencyWarning": False,
        "name": cleaned_name,
        "budgetAmount": budget_amount,
    }

    if exists:
        BUDGET_PUT_ENDPOINT = f"{BUDGET_ENDPOINT}/{budget_uuid}"
        response = requests.put(BUDGET_PUT_ENDPOINT, headers=HEADERS, json=json_data, timeout=60)
    else:
        response = requests.post(BUDGET_ENDPOINT, headers=HEADERS, json=json_data, timeout=60)

    if response.status_code in [200, 201]:
        logging.info(
            "Budget processed successfully for perspective: %s", {perspective['name']}
        )
    else:
        logging.error(
            "Error processing budget for perspective %s: %s", {perspective['name']}, {response.text}
        )


def main():
    """ Main - not sure why we have folder_id, it doesn't get used """
    for folder_id in folder_ids:
        perspectives = fetch_perspectives(folder_id)
        for perspective in perspectives:
            create_or_update_budget(perspective, folder_id)


if __name__ == "__main__":
    main()
