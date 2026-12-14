""" This does some cool stuff """

import logging
import requests

# Set up basic configuration for logging
logging.basicConfig(
    level=logging.DEBUG, format="%(asctime)s - %(levelname)s - %(message)s"
)

# Define Folder IDs

folder_ids = ["FOLDER_ID_HERE"]

# API Endpoints
BASE_URL = "https://app.harness.io"
PERSPECTIVES_ENDPOINT = f"{BASE_URL}/ccm/api/perspective"
HEADERS = {
    "Content-Type": "application/json",
    "x-api-key": "API_KEY_HERE",
}
ACCOUNT_IDENTIFIER = "HARNESS_ACCOUNT_ID_HERE"


def fetch_perspectives(folder_id):
    """ Need a description """
    url = f"{BASE_URL}/ccm/api/perspectiveFolders/{folder_id}/perspectives?accountIdentifier={ACCOUNT_IDENTIFIER}"
    response = requests.get(url, headers=HEADERS)
    if response.status_code == 200:
        return response.json().get("data", [])
    else:
        logging.error(
            f"Failed to fetch perspectives for folder ID {folder_id}: {response.status_code}"
        )
        return []


def main():
    """ Main """
    all_perspectives = (
        []
    )  # Initialize an empty list to collect perspectives from all folders
    for folder_id in folder_ids:
        # Fetch perspectives for each folder ID and extend the list of all perspectives
        perspectives = fetch_perspectives(folder_id)
        all_perspectives.extend(perspectives)

    # Process all collected perspectives
    for perspective in all_perspectives:
        uuid = perspective["id"]
        url = f"{PERSPECTIVES_ENDPOINT}/lastPeriodCost?accountIdentifier={ACCOUNT_IDENTIFIER}&perspectiveId={uuid}&startTime=1704067200&period=MONTHLY"
        response = requests.get(url, headers=HEADERS)
        if response.status_code == 200:
            print(response.json())  # Adjust as needed to process the response
        else:
            logging.error(
                f"Failed to fetch details for perspective ID {uuid}: {response.text}"
            )


if __name__ == "__main__":
    main()
