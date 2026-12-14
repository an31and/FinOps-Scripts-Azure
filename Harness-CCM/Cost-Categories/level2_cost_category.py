""" This does some cool stuff """

import csv
import json
import os

import requests
from harness.harness_helpers import get_cost_category_uuid, send_data
from harness.settings import accountIdentifier, api_key, csv_file, json_data

# csv_file = os.getenv("CSV_FILE")
# api_key = os.getenv("API_KEY")
debug = os.getenv("DEBUG")

name = "App Owners"
fieldName = "ApplicationID"
json_data["name"] = name

# Initialize appmanagers and managers
appmanagers = set()
managers = {}

headers = {
    "Content-Type": "application/json",
    "x-api-key": api_key,
}

params = {"accountIdentifier": accountIdentifier}

# Get the UUID for the cost category
response = send_data(json_data, params, headers, "get")
json_data["uuid"] = get_cost_category_uuid(response, name)

# Read the CSV file
with open(csv_file, "r", encoding="ascii") as file:
    csvreader = csv.reader(file)
    next(csvreader)  # Skip header
    for row in csvreader:
        if row:
            appmanagers.add(row[4])  # Populate appmanagers with unique manager names

# Initialize managers dictionary with keys from appmanagers and empty lists as values
for manager in appmanagers:
    if manager:  # Ensure the manager name is not empty
        managers[manager] = []

# Re-process the CSV file to populate the managers dictionary
with open(csv_file, "r", encoding="ascii") as file:
    csvreader = csv.reader(file)
    next(csvreader)  # Skip header again
    for row in csvreader:
        if row:
            manager_name = row[4]
            if manager_name and manager_name in managers:
                # Corrected to combine Application ID and Name
                managers[manager_name].append(row[0] + " - " + row[2])

# Construct costTargets in json_data based on the populated managers dictionary
json_data["costTargets"] = []
for manager_name, applications in managers.items():
    costTarget = {
        "name": manager_name,
        "rules": [
            {
                "viewConditions": [
                    {
                        "type": "VIEW_ID_CONDITION",
                        "viewField": {
                            "fieldId": get_cost_category_uuid(response, fieldName),
                            "fieldName": fieldName,
                            "identifier": "BUSINESS_MAPPING",
                            "identifierName": "Cost Categories",
                        },
                        "viewOperator": "IN",
                        "values": applications,
                    },
                ],
            },
        ],
    }
    json_data["costTargets"].append(costTarget)

# Output the modified json_data (optional, for verification)
print(json.dumps(json_data, indent=4))

# Make the API call to update the business mapping
response = requests.put(
    "https://app.harness.io/ccm/api/business-mapping",
    params=params,
    headers=headers,
    json=json_data,
    timeout=60,
)

if debug:
    print(response.text)
