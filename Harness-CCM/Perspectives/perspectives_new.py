""" This does some cool stuff """

import logging
import os

import requests
from harness.settings import (
    BASE_URL,
    COST_CATEGORIES_ENDPOINT,
    HEADERS,
    PERSPECTIVES_ENDPOINT,
    accountIdentifier,
    api_key,
)

""" TODO: narrown down to what helpers we need """
from harness.harness_helpers import *

debug = os.getenv("DEBUG")

# Set up basic configuration for logging
logging.basicConfig(
    level=logging.DEBUG, format="%(asctime)s - %(levelname)s - %(message)s"
)

# Define Cost Category IDs and Folder IDs
cost_category_ids = ["Cost_Category_IDs"]
folder_ids = ["Folder_IDs"]

# API Endpoints
COST_CATEGORIES_ENDPOINT = f"{BASE_URL}/ccm/api/business-mapping"
PERSPECTIVES_ENDPOINT = {
    f"{BASE_URL}/ccm/api/perspective" "Content-Type": "application/json",
    "x-api-key": api_key,
}
params_post = {
    "clone": "false",
    "AccountIdentifier": accountIdentifier,
    "updateTotalCost": "false",
}
params_put = {"AccountIdentifier": accountIdentifier, "updateTotalCost": "false"}

allperspectives = (
    f"{PERSPECTIVES_ENDPOINT}/getAllPerspectives?accountIdentifier="
    + accountIdentifier
    + "&pageSize=1000"
)
response = requests.get(allperspectives, headers=HEADERS, timeout=60)
if response.status_code == 200:
    allperspectives_data = response.json()

# View Visualization JSON
perspective_view_app_owners = {
    "viewPreferences": {
        "showAnomalies": False,
        "includeOthers": False,
        "includeUnallocatedCost": False,
        "awsPreferences": None,
    },
    "viewVisualization": {
        "groupBy": {
            "fieldId": "<APPLICATION_ID_COST_CATEGORY_UUID>",
            "fieldName": "ApplicationID",
            "identifier": "BUSINESS_MAPPING",
            "identifierName": "Cost Categories",
        },
        "chartType": "STACKED_LINE_CHART",
    },
    "dataSources": ["BUSINESS_MAPPING", "AZURE"],
    "viewType": "CUSTOMER",
    "viewState": "COMPLETED",
}
perspective_view_executive_owners = {
    "viewPreferences": {
        "showAnomalies": False,
        "includeOthers": False,
        "includeUnallocatedCost": False,
        "awsPreferences": None,
    },
    "viewVisualization": {
        "groupBy": {
            "fieldId": "<APP_OWNERS_COST_CATEGORY_UUID>",
            "fieldName": "App Owners",
            "identifier": "BUSINESS_MAPPING",
            "identifierName": "Cost Categories",
        },
        "chartType": "STACKED_LINE_CHART",
    },
    "dataSources": ["BUSINESS_MAPPING", "AZURE"],
    "viewType": "CUSTOMER",
    "viewState": "COMPLETED",
}
perspective_view_business_units = {
    "viewPreferences": {
        "showAnomalies": False,
        "includeOthers": False,
        "includeUnallocatedCost": False,
        "awsPreferences": None,
    },
    "viewVisualization": {
        "groupBy": {
            "fieldId": "<APPLICATION_ID_COST_CATEGORY_UUID>",
            "fieldName": "ApplicationID",
            "identifier": "BUSINESS_MAPPING",
            "identifierName": "Cost Categories",
        },
        "chartType": "STACKED_LINE_CHART",
    },
    "dataSources": ["BUSINESS_MAPPING", "AWS"],
    "viewType": "CUSTOMER",
    "viewState": "COMPLETED",
}
perspective_view_applicationid = {
    "viewPreferences": {
        "showAnomalies": False,
        "includeOthers": False,
        "includeUnallocatedCost": False,
        "awsPreferences": None,
    },
    "viewVisualization": {
        "groupBy": {
            "fieldId": "azureMeterCategory",
            "fieldName": "Meter category",
            "identifier": "AZURE",
            "identifierName": "Azure",
        },
        "chartType": "STACKED_LINE_CHART",
    },
    "dataSources": ["BUSINESS_MAPPING", "AZURE"],
    "viewType": "CUSTOMER",
    "viewState": "COMPLETED",
}


""" Functions to fetch data"""
""" TODO: Look at this function in harness_helpers """


def fetch_cost_category_details(cost_category_id):
    """Need a description"""
    url = (
        f"{COST_CATEGORIES_ENDPOINT}/{cost_category_id}?accountIdentifier="
        + accountIdentifier
    )
    response = requests.get(url, headers=HEADERS, timeout=60)
    if response.status_code == 200:
        json_data = response.json()
        ccdata = json.dumps(json_data, indent=4)

        if "resource" in json_data:
            return json_data
        else:
            # logging.error(f"Failed to fetch cost category details for ID {cost_category_id}: 'resource' key not found in response")
            return None
    else:
        # logging.error(f"Failed to fetch cost category details for ID {cost_category_id}: {response.status_code}")
        return None


def fetch_perspectives(folder_id):
    """Need a description"""
    url = (
        f"{PERSPECTIVES_ENDPOINT}/getAllPerspectives?accountIdentifier="
        + accountIdentifier
        + "&folderId={folder_id}"
    )
    response = requests.get(url, headers=HEADERS, timeout=60)
    if response.status_code == 200:
        return response.json()["resource"]
    else:
        # logging.error(f"Failed to fetch perspectives for folder ID {folder_id}: {response.status_code}")
        return []


# Function to update or create perspectives
def update_perspective(perspective_json):
    """Need a description"""
    url = f"{PERSPECTIVES_ENDPOINT}"
    print(f"Updating perspective with data: {perspective_json}")
    response = requests.put(
        url, headers=HEADERS, json=perspective_json, params=params_put, timeout=60
    )
    print(response.json)
    return response


def new_perspective(perspective_json):
    """Need a description"""
    url = f"{PERSPECTIVES_ENDPOINT}?accountIdentifier=" + accountIdentifier
    print(f"Creating perspective with data: {perspective_json}")
    response = requests.post(
        url, headers=HEADERS, params=params_post, json=perspective_json, timeout=60
    )
    print(response.json)
    return response


def build_perspective_json(
    adjusted_perspective_name,
    folder_id,
    cost_category_details,
    cost_category_id,
    perspective_name,
):
    """Need a description"""
    perspective_json = {
        "name": adjusted_perspective_name,
        "folderId": folder_id,
        "folderName": cost_category_details["resource"]["name"],
        "viewVersion": "v1",
        "accountID": accountIdentifier,
        "businessMappings": cost_category_id,  # Assuming cost_category_id is used directly for simplicity
        "dataSources": ["AZURE", "BUSINESS_MAPPING"],
        "viewTimeRange": {
            "viewTimeRangeType": "LAST_MONTH",
            "startTime": 0,
            "endTime": 0,
        },
        "viewRules": [
            {
                "viewConditions": [
                    {
                        "type": "VIEW_ID_CONDITION",
                        "viewField": {
                            "fieldId": cost_category_details["resource"][
                                "uuid"
                            ],  # Use cost category ID here
                            "fieldName": cost_category_details["resource"]["name"],
                            "identifierName": "Cost Categories",
                            "identifier": "BUSINESS_MAPPING",
                        },
                        "viewOperator": "IN",
                        "values": [
                            perspective_name
                        ],  # Assuming dynamic values are managed elsewhere or not needed
                    },
                    {
                        "type": "VIEW_ID_CONDITION",
                        "viewField": {
                            "fieldId": "cloudProvider",
                            "fieldName": "Cloud Provider",
                            "identifier": "COMMON",
                            "identifierName": "Common",
                        },
                        "viewOperator": "IN",
                        "values": ["AZURE"],
                    },
                ]
            }
        ],
    }
    return perspective_json


def perspective_exists(adjusted_perspective_name):
    """Function to check if a perspective exists by name"""
    if "data" in allperspectives_data:
        perspectives_datum = allperspectives_data["data"]["views"]
        if isinstance(perspectives_datum, list):
            for perspective_datum in perspectives_datum:
                view_name = perspective_datum.get("name")
                if view_name == adjusted_perspective_name:
                    return perspective_datum.get("id")
                else:
                    return None


def main():
    """Loop through each cost category ID and folder ID"""
    for cost_category_id, folder_id in zip(cost_category_ids, folder_ids):
        # Fetch cost category details
        cost_category_details = fetch_cost_category_details(cost_category_id)
        if cost_category_details:
            for cost_target in cost_category_details["resource"]["costTargets"]:
                perspective_name = cost_target["name"]

                # if not exists:
                if cost_category_details["resource"]["name"] == "ApplicationID":
                    # Use the Cost Target's name for the adjusted_perspective_name
                    adjusted_perspective_name = cost_target["name"]
                    uuid = perspective_exists(adjusted_perspective_name)
                #   print(adjusted_perspective_name)
                else:
                    # Include both the Cost Target's name and the Folder Name
                    adjusted_perspective_name = (
                        cost_target["name"]
                        + " - "
                        + cost_category_details["resource"]["name"]
                    )
                    uuid = perspective_exists(adjusted_perspective_name)

                #   print(adjusted_perspective_name)
                # else:
                #    # Initialize adjusted_perspective_name in case it's not created in the 'if not exists:' block
                #    adjusted_perspective_name = ""

                perspective_json = build_perspective_json(
                    adjusted_perspective_name,
                    folder_id,
                    cost_category_details,
                    cost_category_id,
                    perspective_name,
                )
                # Use Folder Name to determine viewVizualisation JSON
                if cost_category_details["resource"]["name"] == "App Owners":
                    perspective_json.update(perspective_view_app_owners)
                elif cost_category_details["resource"]["name"] == "Executive Owners":
                    perspective_json.update(perspective_view_executive_owners)
                elif cost_category_details["resource"]["name"] == "Business Unit":
                    perspective_json.update(perspective_view_business_units)
                elif cost_category_details["resource"]["name"] == "ApplicationID":
                    perspective_json.update(perspective_view_applicationid)

                if uuid:
                    None
                response = new_perspective(perspective_json)
                print(response.json())

            else:
                perspective_json.update({"uuid": uuid})
                response = update_perspective(perspective_json)
                print(response.json())

            if response.status_code in [200, 201]:
                print(
                    f"Perspective created or updated successfully: {adjusted_perspective_name}"
                )
                print(response.json())
        else:
            print(
                f"Error creating perspective: {adjusted_perspective_name} - {response.text}"
            )
            print(response.json())
    else:
        print(f"Failed to fetch details for cost category {cost_category_id}")


if __name__ == "__main__":
    main()
