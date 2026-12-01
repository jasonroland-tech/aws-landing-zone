#!/usr/bin/env python3
"""Search the organization trail's log files in the Log Archive bucket for one event.

Read only. Uses the AWS CLI you're signed in with (no extra packages). Run it with a
profile that can read the Log Archive bucket, for example the log archive break glass role.

    python3 scripts/find-event.py --bucket lakeview-org-cloudtrail-<log archive id> \\
        --org o-xxxxxxxxxx --account <account the event happened in> \\
        --region us-west-1 --event DescribeVpcs --profile lakeview-logs-breakglass

Why this exists: the region guard blocks every API outside the allowed Regions, including
reading CloudTrail's event history there. The organization trail copies every Region's events
into one bucket, so the evidence is still one search away.
"""
import argparse
import gzip
import json
import subprocess
import sys
from datetime import datetime, timedelta, timezone


def aws(args, profile, binary=False):
    out = subprocess.run(["aws", *args, "--profile", profile], capture_output=True)
    if out.returncode != 0:
        sys.exit(out.stderr.decode().strip() or "aws command failed")
    return out.stdout if binary else out.stdout.decode()


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--bucket", required=True)
    p.add_argument("--org", required=True, help="organization ID, o-...")
    p.add_argument("--account", required=True, help="account the event happened in")
    p.add_argument("--region", required=True, help="Region the event happened in")
    p.add_argument("--event", required=True, help="event name, for example DescribeVpcs")
    p.add_argument("--profile", required=True)
    p.add_argument("--days", type=int, default=1, help="how many days back to search (UTC)")
    a = p.parse_args()

    found = 0
    today = datetime.now(timezone.utc).date()
    for offset in range(a.days + 1):
        day = today - timedelta(days=offset)
        prefix = f"AWSLogs/{a.org}/{a.account}/CloudTrail/{a.region}/{day:%Y/%m/%d}/"
        listing = aws(["s3api", "list-objects-v2", "--bucket", a.bucket, "--prefix", prefix,
                       "--query", "Contents[].Key", "--output", "json"], a.profile)
        keys = json.loads(listing or "null") or []
        for key in keys:
            raw = aws(["s3", "cp", f"s3://{a.bucket}/{key}", "-"], a.profile, binary=True)
            for r in json.loads(gzip.decompress(raw)).get("Records", []):
                if r.get("eventName") != a.event:
                    continue
                found += 1
                print(json.dumps({
                    "eventTime": r.get("eventTime"),
                    "eventName": r.get("eventName"),
                    "awsRegion": r.get("awsRegion"),
                    "who": (r.get("userIdentity") or {}).get("arn"),
                    "errorCode": r.get("errorCode"),
                    "errorMessage": r.get("errorMessage"),
                    "logFile": key.rsplit("/", 1)[-1],
                }, indent=2))

    if not found:
        print(f"No {a.event} events yet for account {a.account} in {a.region}. "
              "Log files arrive about 5 to 15 minutes after the call; try again shortly.")


if __name__ == "__main__":
    main()
