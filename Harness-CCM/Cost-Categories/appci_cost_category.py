""" This does some cool stuff """

import requests

# from settings import accountIdentifier, api_key
from harness_helpers import send_data, get_cost_category_uuid


def update_appci_cost_category(specific_records, api_key, accountIdentifier):
    """Need a description"""
    name = "AppCI"
    json_data_appci = {
        "name": "replace",
        "accountId": accountIdentifier,
        "costTargets": [],
        "sharedCosts": None,
        "unallocatedCost": {
            "strategy": "DISPLAY_NAME",
            "label": "Unattributed",
            "sharingStrategy": None,
            "splits": [],
        },
    }
    json_data_appci["name"] = name

    headers = {
        "Content-Type": "application/json",
        "x-api-key": api_key,
    }

    params = {
        "accountIdentifier": accountIdentifier,
    }

    response_appci = send_data(json_data_appci, params, headers, "get")
    json_data_appci["uuid"] = get_cost_category_uuid(response_appci, name)

    for record in specific_records.values():
        # if not record['ApplicationCI']:
        #     continue
        costTarget = {
            "name": record["ApplicationCI"] + " - " + record["Name"],
            "rules": [
                {
                    "viewConditions": [
                        {
                            "type": "VIEW_ID_CONDITION",
                            "viewField": {
                                "fieldId": "labels.value",
                                "fieldName": "user_applicationci",
                                "identifier": "LABEL",
                                "identifierName": "label",
                            },
                            "viewOperator": "IN",
                            "values": [
                                record["ApplicationCI"],
                                record["ApplicationCI"].lower(),
                            ],
                        },
                    ],
                },
            ],
        }
        json_data_appci["costTargets"].append(costTarget)

    response = requests.put(
        "https://app.harness.io/ccm/api/business-mapping",
        params=params,
        headers=headers,
        json=json_data_appci,
        timeout=60,
    )
    print("appci cost category", response.text)
