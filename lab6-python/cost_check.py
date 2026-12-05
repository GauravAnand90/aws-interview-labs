#!/usr/bin/env python3
"""Read-only report of common AWS waste in one region."""
import boto3


def name_tag(tags):
    for t in tags or []:
        if t["Key"] == "Name":
            return t["Value"]
    return "-"


def main():
    ec2 = boto3.client("ec2")
    print(f"Region: {ec2.meta.region_name}")

    vols = []
    for page in ec2.get_paginator("describe_volumes").paginate(
        Filters=[{"Name": "status", "Values": ["available"]}]
    ):
        vols.extend(page["Volumes"])
    print(f"\nUnattached EBS volumes: {len(vols)}")
    for v in vols:
        print(f"  {v['VolumeId']}  {v['Size']} GiB  {v['VolumeType']}  created {v['CreateTime']:%Y-%m-%d}")

    gp2 = []
    for page in ec2.get_paginator("describe_volumes").paginate(
        Filters=[{"Name": "volume-type", "Values": ["gp2"]}]
    ):
        gp2.extend(page["Volumes"])
    print(f"\ngp2 volumes that could move to gp3: {len(gp2)}")
    for v in gp2:
        print(f"  {v['VolumeId']}  {v['Size']} GiB")

    idle_ips = [a for a in ec2.describe_addresses()["Addresses"] if "AssociationId" not in a]
    print(f"\nElastic IPs not attached to anything: {len(idle_ips)}")
    for a in idle_ips:
        print(f"  {a['PublicIp']}  {a.get('AllocationId', '-')}")

    stopped = []
    for page in ec2.get_paginator("describe_instances").paginate(
        Filters=[{"Name": "instance-state-name", "Values": ["stopped"]}]
    ):
        for r in page["Reservations"]:
            stopped.extend(r["Instances"])
    print(f"\nStopped instances (their disks still cost money): {len(stopped)}")
    for i in stopped:
        print(f"  {i['InstanceId']}  {i['InstanceType']}  {name_tag(i.get('Tags'))}")


if __name__ == "__main__":
    main()
