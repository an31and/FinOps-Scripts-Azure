""" This does some cool stuff """

import logging
import sys
import requests
from harness.settings import accountIdentifier, api_key

# Set up basic configuration for logging
logging.basicConfig(
    level=logging.DEBUG, format="%(asctime)s - %(levelname)s - %(message)s"
)

# Define Folder IDs
input_value = sys.argv[1]
folder_ids = [input_value]

ACCOUNT_IDENTIFIER = accountIdentifier

# API Endpoints
BASE_URL = "https://app.harness.io/ccm/api/"
BUDGET_ENDPOINT = f"{BASE_URL}budgets"
PERSPECTIVES_ENDPOINT = f"{BASE_URL}perspective"
LAST_PERIOD_ENDPOINT = f"{PERSPECTIVES_ENDPOINT}/lastPeriodCost"
PBUDGET_ENDPOINT = f"{BASE_URL}budgets/perspectiveBudgets"

HEADERS = {
    "Content-Type": "application/json",
    "x-api-key": api_key,
}

params = {"AccountIdentifier": ACCOUNT_IDENTIFIER}


def check_budget_exists(perspective_id):
    """Check if a budget already exists for the given Perspective ID."""
    url = f"{PBUDGET_ENDPOINT}/?accountIdentifier={ACCOUNT_IDENTIFIER}&perspectiveId={perspective_id}"
    response = requests.get(url, headers=HEADERS, timeout=60)
    response_data = response.json()
    if response_data["status"] == "SUCCESS" and response_data["data"]:
        budget_data = response_data["data"][0]
        uuid = budget_data.get("uuid")
        return True, uuid
    return False, None


def fetch_perspectives(folder_id):
    """ Fetch perspectives from the API """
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


def get_last_period_spend(perspective_id):
    """ Get last period spend for a perspective """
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


def create_or_update_budget(perspective, folder_id):
    """  Create budgets with dynamic email addressing """
    exists, budget_uuid = check_budget_exists(perspective["id"])
    # cleaned_name = clean_perspective_name(perspective['name'])
    # folder_name = perspective.get('folderName', 'Unknown')
    # email = get_email_address(cleaned_name, folder_name, specific_records)
    email = "finops-team@example.com"
    last_period_spend = get_last_period_spend(perspective["id"])
    budget_amount = last_period_spend * 1.03
    json_data_budgets = {
        "accountId": ACCOUNT_IDENTIFIER,
        "alertThresholds": [
            {"basedOn": "FORECASTED_COST", "emailAddresses": [email], "percentage": 100}
        ],
        "type": "SPECIFIED_AMOUNT",
        "period": "MONTHLY",
        "startTime": 1690848000000,
        "growthRate": 0.3,
        "scope": {"type": "PERSPECTIVE", "viewId": perspective["id"]},
        "budgetMonthlyBreakdown": {"budgetBreakdown": "YEARLY"},
        "disableCurrencyWarning": False,
        "name": perspective["name"],
        "budgetAmount": budget_amount,
    }

    if exists:
        json_data_budgets["uuid"] = budget_uuid
        BUDGET_PUT_ENDPOINT = (
            f"{BASE_URL}budgets/{budget_uuid}?accountIdentifier={ACCOUNT_IDENTIFIER}"
        )
        response = requests.put(
            BUDGET_PUT_ENDPOINT, headers=HEADERS, params=params, json=json_data_budgets,
            timeout=60
        )
    else:
        response = requests.post(
            BUDGET_ENDPOINT, headers=HEADERS, params=params, json=json_data_budgets,
            timeout=60
        )

    if response.status_code in [200, 201]:
        logging.info(
            f"Budget processed successfully for perspective: {perspective['name']}"
        )
    else:
        logging.error(
            f"Error processing budget for perspective {perspective['name']}: {response.text}"
        )


def main():
    """ Main """
    for folder_id in folder_ids:
        perspectives = fetch_perspectives(folder_id)
        if perspectives:
            for perspective in perspectives:
                create_or_update_budget(perspective, folder_id)
        else:
            logging.info(f"No perspectives found for folder ID {folder_id}")


if __name__ == "__main__":
    main()
