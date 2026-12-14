""" This does some cool stuff """

import sys
import requests


def make_post_request(api_key):
    """ Need a description """
    url = "https://app.harness.io/ng/api/connectors/listV2"
    query_params = {
        "accountIdentifier": "YOUR_ACCOUNT_IDENTIFIER",
        "includeAllConnectorsAvailableAtScope": "true",
        "pageIndex": 0,
        "pageSize": 400,
    }
    headers = {"Content-Type": "application/json", "x-api-key": api_key}
    payload = {"types": ["CEAws"], "filterType": "Connector"}

    try:
        response = requests.post(
            url, params=query_params, headers=headers, json=payload, timeout=10
        )
        response.raise_for_status()  # Raises an HTTPError for bad responses
        return response.json()  # or response.text if you expect a text response
    except requests.exceptions.HTTPError as errh:
        print("Http Error:", errh)
    except requests.exceptions.ConnectionError as errc:
        print("Error Connecting:", errc)
    except requests.exceptions.Timeout as errt:
        print("Timeout Error:", errt)
    except requests.exceptions.RequestException as err:
        print("Oops: Something Else", err)


def filter_identifiers_without_governance(data):
    """ Need a description """
    filtered_connectors = []

    # Iterate through the list of connectors in the content of the data
    for connector_data in data.get("data", {}).get("content", []):
        connector = connector_data.get("connector", {})
        features_enabled = connector.get("spec", {}).get("featuresEnabled", [])
        # Check if 'GOVERNANCE' is not in the 'featuresEnabled' list
        if "GOVERNANCE" not in features_enabled:
            name = connector.get("name")
            identifier = connector.get("identifier")
            aws_account_id = connector.get("spec", {}).get("awsAccountId")
            cross_account_access = connector.get("spec", {}).get("crossAccountAccess")
            account_identifier = connector.get("accountIdentifier")
            # isAWSGovCloudAccount = connector.get("spec", {}).get("isAWSGovCloudAccount")

            # Check if both identifier and aws_account_id are present
            if identifier and aws_account_id:
                filtered_connector = {
                    "name": name,
                    "identifier": identifier,
                    "awsAccountId": aws_account_id,
                    "crossAccountAccess": cross_account_access,
                    "accountIdentifier": account_identifier,
                    # "isAWSGovCloudAccount": isAWSGovCloudAccount
                }
                filtered_connectors.append(filtered_connector)

    return filtered_connectors


def update_connector(filtered_connectors, api_key):
    """ Need a description """
    updated_count = 0
    for connector in filtered_connectors:
        url = f"https://app.harness.io/ng/api/connectors?accountIdentifier={connector['accountIdentifier']}"
        headers = {"Content-Type": "application/json", "x-api-key": api_key}
        payload = {
            "connector": {
                "name": connector["name"],
                "identifier": connector["identifier"],
                "description": None,
                "accountIdentifier": connector["accountIdentifier"],
                "orgIdentifier": None,
                "projectIdentifier": None,
                "tags": {},
                "type": "CEAws",
                "spec": {
                    "crossAccountAccess": connector["crossAccountAccess"],
                    "curAttributes": None,
                    "awsAccountId": connector["awsAccountId"],
                    # "isAWSGovCloudAccount": connector["isAWSGovCloudAccount"],
                    "featuresEnabled": ["VISIBILITY", "OPTIMIZATION", "GOVERNANCE"],
                },
            }
        }
        response = requests.put(url, headers=headers, json=payload)
        if response.status_code == 200:
            updated_count += 1
        else:
            print(
                f"Failed to update connector {connector['identifier','awsAccountId']}"
            )

    print(f"Updated {updated_count} connectors.")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: python script.py <API_KEY>")
        sys.exit(1)
    api_key = sys.argv[1]
    data = make_post_request(api_key)
    if data:
        filtered_results = filter_identifiers_without_governance(data)
        update_connector(filtered_results, api_key)
