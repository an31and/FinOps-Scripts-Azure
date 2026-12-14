import requests
import logging

# --- Logging Setup ---
logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')

# --- Configuration ---
BASE_URL = "https://app.harness.io/ccm/api/"
ACCOUNT_IDENTIFIER = 'YOUR_ACCOUNT_IDENTIFIER'
HEADERS = {
    'Content-Type': 'application/json',
    'x-api-key': 'YOUR_HARNESS_API_KEY',
}
COST_CATEGORIES_ENDPOINT = f"{BASE_URL}business-mapping"
PERSPECTIVES_FOLDER_ENDPOINT = f"{BASE_URL}perspectiveFolders"
PERSPECTIVES_ENDPOINT = f"{BASE_URL}perspective"

cost_category_ids = [

]
folder_ids = [

]

# --- Fetch Cost Category by UUID ---
def fetch_business_mapping(cost_category_id):
    url = f"{COST_CATEGORIES_ENDPOINT}/{cost_category_id}?accountIdentifier={ACCOUNT_IDENTIFIER}"
    response = requests.get(url, headers=HEADERS)
    if response.status_code == 200:
        return response.json()
    logging.error(f"Failed to fetch cost category {cost_category_id}: {response.text}")
    return None

# --- Fetch existing perspectives from folder ---
def fetch_existing_perspective_names(folder_id):
    url = f"{PERSPECTIVES_FOLDER_ENDPOINT}/{folder_id}/perspectives?accountIdentifier={ACCOUNT_IDENTIFIER}"
    response = requests.get(url, headers=HEADERS)
    if response.status_code != 200:
        logging.error(f"Failed to fetch perspectives in folder {folder_id}: {response.status_code}")
        return set()
    data = response.json().get("resource", {}).get("views", [])
    return set(view["name"] for view in data)

# --- Create new perspective ---
def create_perspective(perspective_json):
    url = f"{PERSPECTIVES_ENDPOINT}?accountIdentifier={ACCOUNT_IDENTIFIER}"
    response = requests.post(url, headers=HEADERS, json=perspective_json)
    if response.status_code == 200:
        logging.info(f"[CREATED] {perspective_json['name']}")
    else:
        logging.error(f"[FAILED] {perspective_json['name']}: {response.status_code} - {response.text}")

# --- Build the perspective JSON payload ---
def build_perspective_json(cost_target, cost_category_details, folder_id):
    category = cost_category_details['resource']
    return {
        "name": f"{cost_target['name']} - {category['name']}",
        "accountId": ACCOUNT_IDENTIFIER,
        "folderId": folder_id,
        "viewVersion": "v1",
        "viewTimeRange": {
            "viewTimeRangeType": "LAST_MONTH",
            "startTime": 0,
            "endTime": 0
        },
        "viewRules": [
            {
                "viewConditions": [
                    {
                        "type": "VIEW_ID_CONDITION",
                        "viewField": {
                            "fieldId": category["uuid"],
                            "fieldName": category["name"],
                            "identifier": "BUSINESS_MAPPING",
                            "identifierName": None
                        },
                        "viewOperator": "IN",
                        "values": [cost_target["name"]]
                    },
                    {
                        "type": "VIEW_ID_CONDITION",
                        "viewField": {
                            "fieldId": "cloudProvider",
                            "fieldName": "Cloud Provider",
                            "identifier": "COMMON",
                            "identifierName": "Common"
                        },
                        "viewOperator": "IN",
                        "values": ["AZURE"]
                    }
                ]
            }
        ],
        "dataSources": ["BUSINESS_MAPPING", "AZURE"],
        "viewVisualization": {
            "granularity": None,
            "groupBy": {
                "fieldId": "azureMeterCategory",
                "fieldName": "Meter category",
                "identifier": "AZURE",
                "identifierName": "Azure"
            },
            "chartType": "STACKED_TIME_SERIES"
        },
        "viewPreferences": {
            "showAnomalies": True,
            "includeOthers": False,
            "includeUnallocatedCost": False,
            "awsPreferences": None,
            "gcpPreferences": None,
            "azureViewPreferences": {
                "costType": "ACTUAL"
            }
        },
        "viewType": "CUSTOMER",
        "viewState": "COMPLETED"
    }

# --- Main Orchestration ---
def main():
    for cost_category_id, folder_id in zip(cost_category_ids, folder_ids):
        logging.info(f"\n--- Processing category {cost_category_id} in folder {folder_id} ---")
        cost_category_details = fetch_business_mapping(cost_category_id)
        if not cost_category_details or 'resource' not in cost_category_details:
            continue

        existing_names = fetch_existing_perspective_names(folder_id)
        cost_targets = cost_category_details['resource'].get('costTargets', [])

        for cost_target in cost_targets:
            perspective_name = f"{cost_target['name']} - {cost_category_details['resource']['name']}"
            if perspective_name in existing_names:
                logging.info(f"[SKIP] Perspective already exists: {perspective_name}")
                continue

            perspective_json = build_perspective_json(cost_target, cost_category_details, folder_id)
            create_perspective(perspective_json)

if __name__ == "__main__":
    main()
