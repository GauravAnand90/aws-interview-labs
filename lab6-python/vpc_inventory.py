#!/usr/bin/env python3
"""List VPCs and subnets with CIDRs across regions, and flag overlapping VPC CIDRs."""
import argparse
import ipaddress

import boto3
from botocore.exceptions import ClientError


def name_tag(tags):
    for t in tags or []:
        if t["Key"] == "Name":
            return t["Value"]
    return "-"


def get_regions(session):
    ec2 = session.client("ec2")
    return sorted(r["RegionName"] for r in ec2.describe_regions()["Regions"])


def inventory(session, region):
    ec2 = session.client("ec2", region_name=region)
    vpcs = {}
    for page in ec2.get_paginator("describe_vpcs").paginate():
        for v in page["Vpcs"]:
            vpcs[v["VpcId"]] = {
                "region": region,
                "vpc_id": v["VpcId"],
                "name": name_tag(v.get("Tags")),
                "cidr": v["CidrBlock"],
                "default": v.get("IsDefault", False),
                "subnets": [],
            }
    for page in ec2.get_paginator("describe_subnets").paginate():
        for s in page["Subnets"]:
            if s["VpcId"] in vpcs:
                vpcs[s["VpcId"]]["subnets"].append(
                    (name_tag(s.get("Tags")), s["CidrBlock"], s["AvailabilityZone"])
                )
    return list(vpcs.values())


def find_overlaps(vpcs):
    found = []
    for i, a in enumerate(vpcs):
        for b in vpcs[i + 1:]:
            if ipaddress.ip_network(a["cidr"]).overlaps(ipaddress.ip_network(b["cidr"])):
                found.append((a, b))
    return found


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--regions", nargs="*", help="Regions to scan (default: all enabled)")
    args = parser.parse_args()

    session = boto3.Session()
    regions = args.regions or get_regions(session)
    all_vpcs = []

    for region in regions:
        try:
            vpcs = inventory(session, region)
        except ClientError as e:
            print(f"{region}: skipped ({e.response['Error']['Code']})")
            continue
        all_vpcs.extend(vpcs)
        for v in vpcs:
            flag = " (default VPC)" if v["default"] else ""
            print(f"\n{region}  {v['vpc_id']}  {v['name']}  {v['cidr']}{flag}")
            for name, cidr, az in sorted(v["subnets"], key=lambda x: ipaddress.ip_network(x[1])):
                print(f"    {name:<12} {cidr:<18} {az}")

    print("\nOverlapping VPC CIDRs:")
    overlaps = find_overlaps(all_vpcs)
    if not overlaps:
        print("  none")
    for a, b in overlaps:
        print(f"  {a['region']} {a['vpc_id']} {a['cidr']}  <->  {b['region']} {b['vpc_id']} {b['cidr']}")


if __name__ == "__main__":
    main()
