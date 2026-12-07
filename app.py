import json
import os
import uuid
import boto3

endpoint = os.environ.get("AWS_ENDPOINT_URL", "http://localhost:4566")
dynamodb = boto3.resource("dynamodb", endpoint_url=endpoint)
table = dynamodb.Table("Tasks")

def handler(event, context):
    headers = {
        "Content-Type": "application/json",
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "GET,POST,OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type"
    }
    method = event.get("httpMethod", "GET")

    if method == "OPTIONS":
        return {"statusCode": 200, "headers": headers, "body": ""}

    if method == "POST":
        body = json.loads(event.get("body") or "{}")
        item = {
            "task_id": str(uuid.uuid4())[:8],
            "title": body.get("title", "Untitled Task")
        }
        table.put_item(Item=item)
        return {"statusCode": 201, "headers": headers, "body": json.dumps(item)}

    # Default: GET all tasks
    items = table.scan().get("Items", [])
    return {"statusCode": 200, "headers": headers, "body": json.dumps(items)}
