#!/usr/bin/env python3
"""List, add or update, and delete A records in a Route 53 hosted zone."""
import argparse
import ipaddress
import sys

import boto3

r53 = boto3.client("route53")


def zone_name(zone_id):
    return r53.get_hosted_zone(Id=zone_id)["HostedZone"]["Name"]


def fqdn(name, zone):
    name = name.rstrip(".")
    zone = zone.rstrip(".")
    return f"{name}." if name.endswith(zone) else f"{name}.{zone}."


def list_records(zone_id):
    for page in r53.get_paginator("list_resource_record_sets").paginate(HostedZoneId=zone_id):
        for rr in page["ResourceRecordSets"]:
            values = [v["Value"] for v in rr.get("ResourceRecords", [])]
            print(f"{rr['Name']:<35} {rr['Type']:<6} {str(rr.get('TTL', '-')):<6} {', '.join(values)}")


def find_a_record(zone_id, name):
    resp = r53.list_resource_record_sets(
        HostedZoneId=zone_id, StartRecordName=name, StartRecordType="A", MaxItems="1"
    )
    for rr in resp["ResourceRecordSets"]:
        if rr["Name"] == name and rr["Type"] == "A":
            return rr
    return None


def submit(zone_id, action, record):
    resp = r53.change_resource_record_sets(
        HostedZoneId=zone_id,
        ChangeBatch={
            "Comment": f"{action} {record['Name']} via dns_records.py",
            "Changes": [{"Action": action, "ResourceRecordSet": record}],
        },
    )
    change_id = resp["ChangeInfo"]["Id"]
    print(f"{action} {record['Name']} submitted ({change_id}), waiting for INSYNC...")
    r53.get_waiter("resource_record_sets_changed").wait(Id=change_id)
    print("done")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zone-id", required=True)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("list")
    up = sub.add_parser("upsert")
    up.add_argument("name")
    up.add_argument("ip")
    up.add_argument("--ttl", type=int, default=300)
    rm = sub.add_parser("delete")
    rm.add_argument("name")
    args = parser.parse_args()

    if args.command == "list":
        list_records(args.zone_id)
        return

    name = fqdn(args.name, zone_name(args.zone_id))

    if args.command == "upsert":
        try:
            ipaddress.ip_address(args.ip)
        except ValueError:
            sys.exit(f"Not a valid IP address: {args.ip}")
        record = {"Name": name, "Type": "A", "TTL": args.ttl, "ResourceRecords": [{"Value": args.ip}]}
        submit(args.zone_id, "UPSERT", record)

    elif args.command == "delete":
        record = find_a_record(args.zone_id, name)
        if not record:
            sys.exit(f"No A record found for {name}")
        submit(args.zone_id, "DELETE", record)


if __name__ == "__main__":
    main()
