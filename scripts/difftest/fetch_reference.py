#!/usr/bin/env python3
# MoonRoute infrastructure, no OSRM source.
"""Fetch a query JSONL file from an already running reference server."""

import argparse
import json
import urllib.error
import urllib.request


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("address")
    parser.add_argument("queries")
    parser.add_argument("output")
    parser.add_argument("--timeout", type=float, default=30.0)
    args = parser.parse_args()
    base = args.address.rstrip("/")
    with open(args.queries, encoding="utf-8") as source, open(args.output, "w", encoding="utf-8", newline="\n") as output:
        for line in source:
            if not line.strip():
                continue
            query = json.loads(line)
            row = {"id": query["id"]}
            try:
                request = urllib.request.Request(base + query["url"], method="GET")
                with urllib.request.urlopen(request, timeout=args.timeout) as response:
                    status = response.status
                    content = response.read().decode("utf-8", errors="replace")
            except urllib.error.HTTPError as error:
                status = error.code
                content = error.read().decode("utf-8", errors="replace")
            except (urllib.error.URLError, TimeoutError, OSError) as error:
                row.update({"status": None, "body": str(error), "raw": True, "error": True})
                output.write(json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n")
                continue
            try:
                body = json.loads(content)
                row.update({"status": status, "body": body})
            except ValueError:
                row.update({"status": status, "body": content, "raw": True})
            output.write(json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    main()
