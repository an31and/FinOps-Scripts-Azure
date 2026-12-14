""" This does some cool stuff """

import csv
import os

import requests
from harness.settings import accountIdentifier, api_key, csv_file, json_data

# Settings
# accountIdentifier = os.getenv("ACCOUNTIDENTIFIER")
# api_key = os.getenv("API_KEY")
# csv_file = os.getenv("CSV_FILE")
debug = os.getenv("DEBUG")

# Initialize json_data with your specified structure
json_data = {
    "uuid": "<APPLICATION_ID_COST_CATEGORY_UUID>",
    "name": "ApplicationID",
    "accountId": accountIdentifier,
    "costTargets": [],
    "sharedCosts": None,
    "unallocatedCost": {
        "strategy": "DISPLAY_NAME",
        "label": "Unattributed",
        "sharingStrategy": None,
        "splits": None,
    },
    "dataSources": ["BUSINESS_MAPPING"],
}

headers = {
    "Content-Type": "application/json",
    "x-api-key": api_key,
}

params = {
    "accountIdentifier": accountIdentifier,
}

with open(csv_file, "r", encoding="ascii") as file:
    csvreader = csv.reader(file)
    next(csvreader)  # Skip the header row
    for row in csvreader:
        costTarget = {
            "name": row[0] + " - " + row[2],
            "rules": [
                {
                    "viewConditions": [
                        {
                            "type": "VIEW_ID_CONDITION",
                            "viewField": {
                                "fieldId": "labels.value",
                                "fieldName": "AppID",
                                "identifier": "LABEL",
                                "identifierName": "label",
                            },
                            "viewOperator": "IN",
                            "values": [row[0].upper(), row[0].lower()],
                        },
                    ],
                },
            ],
        }
        json_data["costTargets"].append(costTarget)

# Sending POST request
response = requests.put(
    "https://app.harness.io/ccm/api/business-mapping",
    params=params,
    headers=headers,
    json=json_data,
    timeout=60,
)

print(f"Response status code: {response.status_code}")

if debug:
    print(response.text)

print(f"Number of cost targets: {len(json_data['costTargets'])}")

del json_data
