#!/usr/bin/env python3
"""Get AWS IP ranges for a service and region, or check whether an IP belongs to AWS."""
import argparse
import ipaddress
import sys

import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry

URL = "https://ip-ranges.amazonaws.com/ip-ranges.json"


def session_with_retries():
    session = requests.Session()
    retry = Retry(
        total=3,
        backoff_factor=1,
        status_forcelist=[429, 500, 502, 503, 504],
        allowed_methods=["GET"],
    )
    session.mount("https://", HTTPAdapter(max_retries=retry))
    return session


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--service", default="EC2")
    parser.add_argument("--region", default="us-east-2")
    parser.add_argument("--check-ip")
    args = parser.parse_args()

    try:
        resp = session_with_retries().get(URL, timeout=10)
        resp.raise_for_status()
    except requests.RequestException as e:
        sys.exit(f"Could not fetch AWS IP ranges: {e}")

    data = resp.json()
    print(f"syncToken {data['syncToken']}  created {data['createDate']}")

    if args.check_ip:
        ip = ipaddress.ip_address(args.check_ip)
        hits = [p for p in data["prefixes"] if ip in ipaddress.ip_network(p["ip_prefix"])]
        if not hits:
            print(f"{ip} is not in AWS's published ranges")
        for p in hits:
            print(f"{ip} is in {p['ip_prefix']}  service={p['service']}  region={p['region']}")
        return

    prefixes = sorted(
        {p["ip_prefix"] for p in data["prefixes"] if p["service"] == args.service and p["region"] == args.region},
        key=ipaddress.ip_network,
    )
    print(f"{len(prefixes)} {args.service} prefixes in {args.region}:")
    for cidr in prefixes:
        print(f"  {cidr}")


if __name__ == "__main__":
    main()
