""" This does some cool stuff """

import requests

# from settings import api_key, accountIdentifier
from harness_helpers import get_cost_category_uuid, send_data


def update_app_manager_cost_category(specific_records, api_key, accountIdentifier):
    """ Need a description """
    name = "App Managers"
    fieldName = "AppCI"
    json_data_app_manager = {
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
    json_data_app_manager["name"] = name
    appmanagers = []
    headers = {
        "Content-Type": "application/json",
        "x-api-key": api_key,
    }

    params = {"accountIdentifier": accountIdentifier}

    response_app_manager = send_data(json_data_app_manager, params, headers, "get")
    json_data_app_manager["uuid"] = get_cost_category_uuid(response_app_manager, name)

    # Extract app managers from specific records
    for record in specific_records.values():
        try:
            app_manager = record["app_manager"]
            appmanagers.append(app_manager)
        except KeyError:
            continue

    appmanagers = list(set(appmanagers))

    managers = {}
    for record in specific_records.values():
        try:
            manager = record["app_manager"]
        except KeyError:
            continue

        application_name = record["ApplicationCI"] + " - " + record["Name"]

        if not manager:
            print("Skipping...")
            continue

        if manager not in managers:
            managers[manager] = []

        if application_name not in managers[manager]:
            managers[manager].append(application_name)

    for x in managers:
        costTarget = {
            "name": x,
            "rules": [
                {
                    "viewConditions": [
                        {
                            "type": "VIEW_ID_CONDITION",
                            "viewField": {
                                "fieldId": get_cost_category_uuid(
                                    response_app_manager, fieldName
                                ),
                                "fieldName": fieldName,
                                "identifier": "BUSINESS_MAPPING",
                                "identifierName": "Cost Categories",
                            },
                            "viewOperator": "IN",
                            "values": managers[x],
                        },
                    ],
                },
            ],
        }
        json_data_app_manager["costTargets"].append(costTarget)

    response = requests.put(
        "https://app.harness.io/ccm/api/business-mapping",
        params=params,
        headers=headers,
        json=json_data_app_manager,
        timeout=60,
    )
    print("appmanager cost category", response.text)
