import os

import boto3

ec2 = boto3.client("ec2")
TAG_KEY = os.environ.get("TAG_KEY", "Schedule")
TAG_VALUE = os.environ.get("TAG_VALUE", "office-hours")


def handler(event, context):
    action = event.get("action", "stop")
    state = "running" if action == "stop" else "stopped"
    ids = []
    for page in ec2.get_paginator("describe_instances").paginate(
        Filters=[
            {"Name": f"tag:{TAG_KEY}", "Values": [TAG_VALUE]},
            {"Name": "instance-state-name", "Values": [state]},
        ]
    ):
        for r in page["Reservations"]:
            ids.extend(i["InstanceId"] for i in r["Instances"])

    if ids and action == "stop":
        ec2.stop_instances(InstanceIds=ids)
    elif ids and action == "start":
        ec2.start_instances(InstanceIds=ids)

    result = {"action": action, "instances": ids}
    print(result)
    return result
