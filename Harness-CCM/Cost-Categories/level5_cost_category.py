""" This does some cool stuff """

import csv

import os

import requests
from harness.harness_helpers import get_cost_category_uuid, send_data
from harness.settings import accountIdentifier, api_key, csv_file, json_data

debug = os.getenv("DEBUG")

name = "VPs"
fieldName = "Managing Directors"

json_data["name"] = name

vps = []
headers = {
    "Content-Type": "application/json",
    "x-api-key": api_key,
}

params = {
    "accountIdentifier": accountIdentifier,
}

response = send_data(json_data, params, headers, "get")
json_data["uuid"] = get_cost_category_uuid(response, name)

vps = {}
with open(csv_file, "r", encoding="ascii") as file:
    csvreader = csv.reader(file)
    next(csvreader)
    for i, row in enumerate(csvreader):
        if not row[6]:
            continue
        if row[6] not in vps:
            vps[row[6]] = []
        if row[4] not in vps[row[6]]:
            vps[row[6]].append(row[4])

for x in vps:
    costTarget = {
        "name": x,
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
                        "values": vps[x],
                    },
                ],
            },
        ],
    }

    json_data["costTargets"].append(costTarget)


response = requests.put(
    "https://app.harness.io/ccm/api/business-mapping",
    params=params,
    headers=headers,
    json=json_data,
    timeout=60,
)

if debug:
    print(response.text)
