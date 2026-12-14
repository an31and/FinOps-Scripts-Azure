""" This does some cool stuff """

import csv

import os

import requests
from harness.harness_helpers import get_cost_category_uuid, send_data
from harness.settings import accountIdentifier, api_key, csv_file, json_data

debug = os.getenv("DEBUG")

name = "Executive Owners"
fieldName = "App Owners"  # Adjusted as per your latest requirement
json_data["name"] = name

# Initialize directors dictionary to hold Executive Owners and their IT Application Owners
directors = {}

headers = {
    "Content-Type": "application/json",
    "x-api-key": api_key,
}

params = {"accountIdentifier": accountIdentifier}

# Get the UUID for the cost category
response = send_data(json_data, params, headers, "get")
json_data["uuid"] = get_cost_category_uuid(response, name)

# Read the CSV file to populate the directors dictionary
with open(csv_file, "r", encoding="ascii") as file:
    csvreader = csv.reader(file)
    next(csvreader)  # Skip header
    for row in csvreader:
        executive_owner = row[6]  # Client Executive Owners
        it_application_owner = row[4]  # IT Application Owners
        if executive_owner:  # Ensure the executive owner name is not empty
            if executive_owner not in directors:
                directors[executive_owner] = []
            # Ensure unique IT Application Owners for each Executive Owner
            if it_application_owner not in directors[executive_owner]:
                directors[executive_owner].append(it_application_owner)

# Construct costTargets in json_data based on the populated directors dictionary
json_data["costTargets"] = []
for executive_owner, it_owners in directors.items():
    costTarget = {
        "name": executive_owner,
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
                        "values": it_owners,
                    },
                ],
            },
        ],
    }
    json_data["costTargets"].append(costTarget)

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
