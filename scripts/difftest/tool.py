#!/usr/bin/env python3
# MoonRoute infrastructure, no OSRM source.
"""Deterministic query generation and response comparison for routing runs."""

import argparse
import html
import json
import math
import os
import sys
from collections import Counter, defaultdict


SERVICES = ("route", "table", "nearest", "match", "trip")


class SplitMix64:
    def __init__(self, seed):
        self.state = seed & ((1 << 64) - 1)

    def random(self):
        self.state = (self.state + 0x9E3779B97F4A7C15) & ((1 << 64) - 1)
        value = self.state
        value = ((value ^ (value >> 30)) * 0xBF58476D1CE4E5B9) & ((1 << 64) - 1)
        value = ((value ^ (value >> 27)) * 0x94D049BB133111EB) & ((1 << 64) - 1)
        value ^= value >> 31
        return (value >> 11) / float(1 << 53)

    def randint(self, low, high):
        return low + int(self.random() * (high - low + 1))

    def getrandbits(self, width):
        return int(self.random() * (1 << width))

    def randrange(self, start, stop=None):
        if stop is None:
            start, stop = 0, start
        return self.randint(start, stop - 1)

    def uniform(self, low, high):
        return low + self.random() * (high - low)

    def choice(self, values):
        return values[self.randint(0, len(values) - 1)]


def read_jsonl(path):
    rows = {}
    with open(path, encoding="utf-8") as stream:
        for number, line in enumerate(stream, 1):
            if not line.strip():
                continue
            try:
                row = json.loads(line)
                rows[str(row["id"])] = row
            except (ValueError, KeyError, TypeError) as error:
                rows[f"__invalid_{number}"] = {"id": f"__invalid_{number}", "raw": True, "error": str(error)}
    return rows


def point(rng, bbox):
    west, south, east, north = bbox
    return (west + rng.random() * (east - west), south + rng.random() * (north - south))


def coord_text(points):
    return ";".join(f"{lon:.6f},{lat:.6f}" for lon, lat in points)


def make_query(rng, service, index, bbox, profile):
    if service == "match":
        # Choose one heading for the complete trace, with a start that leaves room
        # for the longest possible 80 m steps in that heading.
        count = rng.randint(5, 20)
        angle = rng.random() * 2 * math.pi
        step = rng.uniform(20, 80)
        dx = math.cos(angle) * step / (111320 * max(0.05, math.cos(math.radians((bbox[1] + bbox[3]) / 2))))
        dy = math.sin(angle) * step / 111320
        total_dx, total_dy = (count - 1) * dx, (count - 1) * dy
        low_x, high_x = max(bbox[0], bbox[0] - total_dx), min(bbox[2], bbox[2] - total_dx)
        low_y, high_y = max(bbox[1], bbox[1] - total_dy), min(bbox[3], bbox[3] - total_dy)
        if low_x > high_x or low_y > high_y:
            scale = min((bbox[2] - bbox[0]) / max(abs(total_dx), 1e-15), (bbox[3] - bbox[1]) / max(abs(total_dy), 1e-15), 1.0)
            dx *= scale
            dy *= scale
            total_dx, total_dy = (count - 1) * dx, (count - 1) * dy
            low_x, high_x = max(bbox[0], bbox[0] - total_dx), min(bbox[2], bbox[2] - total_dx)
            low_y, high_y = max(bbox[1], bbox[1] - total_dy), min(bbox[3], bbox[3] - total_dy)
        start = (rng.uniform(low_x, high_x), rng.uniform(low_y, high_y))
        points = [(start[0] + i * dx, start[1] + i * dy) for i in range(count)]
        timestamp = 1_600_000_000
        timestamps = []
        for _ in range(count):
            timestamps.append(str(timestamp))
            timestamp += rng.randint(1, 4)
        params = "timestamps=" + ";".join(timestamps)
    else:
        limits = {"route": (2, 5), "table": (3, 25), "nearest": (1, 1), "trip": (3, 10)}
        count = rng.randint(*limits[service])
        points = [point(rng, bbox) for _ in range(count)]
        if service == "route":
            params = "&".join((f"overview={rng.choice(['false', 'simplified', 'full'])}", f"steps={str(bool(rng.getrandbits(1))).lower()}", f"alternatives={rng.randint(0, 2)}", f"annotations={rng.choice(['false', 'true', 'duration,distance'])}"))
        elif service == "table":
            source = rng.randrange(count)
            destination = rng.randrange(count)
            params = f"sources={source};{rng.randrange(source, count)}&destinations={destination};{rng.randrange(destination, count)}&annotations=duration,distance"
        elif service == "nearest":
            params = f"number={rng.randint(1, 5)}"
        else:
            roundtrip = rng.choice(("true", "false"))
            source, destination = rng.choice((("first", "last"), ("any", "any"), ("first", "any"), ("any", "last")))
            params = f"roundtrip={roundtrip}&source={source}&destination={destination}"
    url = f"/{service}/v1/{profile}/{coord_text(points)}?{params}"
    return {"id": f"{service}-{index:06d}", "service": service, "url": url}


def generate(args):
    bbox = tuple(float(x) for x in args.bbox.split(","))
    if len(bbox) != 4 or bbox[0] >= bbox[2] or bbox[1] >= bbox[3]:
        raise ValueError("bbox must be west,south,east,north with positive area")
    if args.count < 0:
        raise ValueError("count must be non-negative")
    services = [value for value in args.services.split(",") if value]
    if not services or any(value not in SERVICES for value in services):
        raise ValueError("services must be a non-empty subset of " + ",".join(SERVICES))
    rng = SplitMix64(args.seed)
    counts = [args.count // len(services) + (1 if i < args.count % len(services) else 0) for i in range(len(services))]
    with open(args.out, "w", encoding="utf-8", newline="\n") as output:
        for service, count in zip(services, counts):
            for index in range(1, count + 1):
                output.write(json.dumps(make_query(rng, service, index, bbox, args.profile), separators=(",", ":"), ensure_ascii=False) + "\n")


def number_close(a, b, tolerance):
    if a is None or b is None:
        return a is None and b is None
    try:
        a, b = float(a), float(b)
    except (TypeError, ValueError):
        return a == b
    difference = abs(a - b)
    return difference <= tolerance["absolute"] or difference <= max(abs(a), abs(b)) * tolerance["relative"]


def response(row):
    if row is None:
        return None, None, "missing"
    status = row.get("status")
    body = row.get("body")
    if row.get("error") or row.get("raw"):
        return status, body, "error"
    if isinstance(body, str):
        try:
            body = json.loads(body)
        except ValueError:
            return status, body, "error"
    if not isinstance(body, dict):
        return status, body, "error"
    return status, body, None


def compare_pair(query, ref_row, cand_row, tolerance):
    rs, rb, re = response(ref_row)
    cs, cb, ce = response(cand_row)
    result = {"id": query["id"], "service": query.get("service", "unknown"), "url": query.get("url", ""), "category": "consistent", "reference": ref_row, "candidate": cand_row, "differences": []}
    if re or ce:
        result["category"] = "error"
        result["differences"].append("missing response or invalid JSON")
        return result
    if rs != cs:
        result["category"] = "inconsistent"
        result["differences"].append(f"HTTP status {rs} != {cs}")
        return result
    if rb.get("code") != cb.get("code"):
        result["category"] = "inconsistent"
        result["differences"].append(f"code {rb.get('code')} != {cb.get('code')}")
        return result
    if rb.get("code") != "Ok":
        return result
    service = result["service"]
    equivalent = False
    if service in ("route", "trip"):
        lefts = rb.get("routes", []) if service == "route" else rb.get("trips", [])
        rights = cb.get("routes", []) if service == "route" else cb.get("trips", [])
        left, right = (lefts[0] if lefts else {}), (rights[0] if rights else {})
        weights_equal = number_close(left.get("weight"), right.get("weight"), tolerance)
        metrics_equal = all(number_close(left.get(field), right.get(field), tolerance) for field in ("weight", "duration", "distance"))
        if service == "trip":
            metrics_equal = len(lefts) == len(rights) and all(
                all(number_close(a.get(field), b.get(field), tolerance) for field in ("weight", "duration", "distance"))
                for a, b in zip(lefts, rights)
            )
        for field in ("weight", "duration", "distance"):
            if not number_close(left.get(field), right.get(field), tolerance): result["differences"].append(difference(field, left.get(field), right.get(field)))
        if service == "route":
            snapping_equal = waypoints_equal(rb.get("waypoints", []), cb.get("waypoints", []), tolerance)
            if not snapping_equal:
                result["differences"].append("route waypoint snapping differs")
            if len(lefts) != len(rights):
                equivalent = True
                result["differences"].append("alternative count differs")
            left_names = [[step.get("name") for step in leg.get("steps", [])] for leg in left.get("legs", [])]
            right_names = [[step.get("name") for step in leg.get("steps", [])] for leg in right.get("legs", [])]
            if left.get("geometry") != right.get("geometry") or left_names != right_names:
                result["differences"].append("route geometry or road details differ")
                equivalent = weights_equal
        else:
            if len(lefts) != len(rights):
                result["differences"].append("trip count differs")
            else:
                for trip_index, (left_trip, right_trip) in enumerate(zip(lefts, rights)):
                    trip_metrics_equal = all(number_close(left_trip.get(field), right_trip.get(field), tolerance) for field in ("weight", "duration", "distance"))
                    for field in ("weight", "duration", "distance"):
                        if not number_close(left_trip.get(field), right_trip.get(field), tolerance):
                            result["differences"].append(difference(f"trip {trip_index} {field}", left_trip.get(field), right_trip.get(field)))
                    left_names = [[step.get("name") for step in leg.get("steps", [])] for leg in left_trip.get("legs", [])]
                    right_names = [[step.get("name") for step in leg.get("steps", [])] for leg in right_trip.get("legs", [])]
                    if left_trip.get("geometry") != right_trip.get("geometry") or left_names != right_names:
                        result["differences"].append(f"trip {trip_index} geometry or road details differ")
                        equivalent = equivalent or (trip_metrics_equal and number_close(left_trip.get("weight"), right_trip.get("weight"), tolerance))
                    if not trip_metrics_equal:
                        equivalent = False
            left_order = [w.get("waypoint_index") for w in rb.get("waypoints", [])]
            right_order = [w.get("waypoint_index") for w in cb.get("waypoints", [])]
            if left_order != right_order:
                result["differences"].append("waypoint order differs")
                equivalent = len(lefts) == len(rights) and all(number_close(x.get("weight"), y.get("weight"), tolerance) for x, y in zip(lefts, rights))
        if result["differences"]:
            may_equate = equivalent and metrics_equal
            if service == "route": may_equate = may_equate and snapping_equal
            result["category"] = "equivalent" if may_equate else "inconsistent"
    elif service == "table":
        for field in ("durations", "distances"):
            a, b = rb.get(field), cb.get(field)
            if a != b and not matrix_close(a, b, tolerance): result["differences"].append(f"{field} cells differ: reference={a!r}, candidate={b!r}")
        for field in ("sources", "destinations"):
            if not waypoints_equal(rb.get(field, []), cb.get(field, []), tolerance): result["differences"].append(f"{field} snapping differs")
        if result["differences"]: result["category"] = "inconsistent"
    elif service == "nearest":
        a = sorted(rb.get("waypoints", []), key=lambda item: (item.get("distance", math.inf), tuple(item.get("location", []))))
        b = sorted(cb.get("waypoints", []), key=lambda item: (item.get("distance", math.inf), tuple(item.get("location", []))))
        if len(a) != len(b) or any(not waypoint_close(x, y, tolerance) for x, y in zip(a, b)):
            result["differences"].append("nearest waypoints differ after distance sorting")
            result["category"] = "inconsistent"
    elif service == "match":
        a, b = rb.get("matchings", []), cb.get("matchings", [])
        if len(a) != len(b): result["differences"].append("matching count differs")
        else:
            for x, y in zip(a, b):
                for field in ("weight", "duration", "distance"):
                    if not number_close(x.get(field), y.get(field), tolerance): result["differences"].append(difference(f"matching {field}", x.get(field), y.get(field)))
                if not number_close(x.get("confidence"), y.get("confidence"), {"absolute": tolerance["confidence"], "relative": 0}): result["differences"].append(difference("confidence", x.get("confidence"), y.get("confidence")))
        if [point is None for point in rb.get("tracepoints", [])] != [point is None for point in cb.get("tracepoints", [])]: result["differences"].append("tracepoint null positions differ")
        if result["differences"]: result["category"] = "inconsistent"
    if result["category"] == "consistent":
        result["key_fields"] = {"reference": key_fields(service, rb), "candidate": key_fields(service, cb)}
    return result


def matrix_close(a, b, tolerance):
    return isinstance(a, list) and isinstance(b, list) and len(a) == len(b) and all((x is None and y is None) or (isinstance(x, list) and isinstance(y, list) and len(x) == len(y) and all(number_close(m, n, tolerance) for m, n in zip(x, y))) for x, y in zip(a, b))


def coordinate_close(a, b, tolerance):
    return isinstance(a, list) and isinstance(b, list) and len(a) == len(b) and all(number_close(x, y, {"absolute": tolerance["coordinate"], "relative": 0}) for x, y in zip(a, b))


def difference(field, reference, candidate):
    try:
        delta = abs(float(reference) - float(candidate))
    except (TypeError, ValueError):
        delta = None
    return f"{field}: reference={reference!r}, candidate={candidate!r}, absolute_delta={delta!r}"


def waypoint_close(a, b, tolerance):
    return number_close(a.get("distance"), b.get("distance"), tolerance) and a.get("name") == b.get("name") and coordinate_close(a.get("location"), b.get("location"), tolerance)


def waypoints_equal(a, b, tolerance):
    return isinstance(a, list) and isinstance(b, list) and len(a) == len(b) and all(waypoint_close(x, y, tolerance) for x, y in zip(a, b))


def key_fields(service, body):
    return {key: body.get(key) for key in ({"route": ("code", "routes", "waypoints"), "table": ("code", "durations", "distances", "sources", "destinations"), "nearest": ("code", "waypoints"), "match": ("code", "matchings", "tracepoints"), "trip": ("code", "trips", "waypoints")}.get(service, ("code",)))}


def compare(args):
    queries, references, candidates = read_jsonl(args.queries), read_jsonl(args.reference), read_jsonl(args.candidate)
    tol = {"absolute": args.abs_tol, "relative": args.rel_tol, "coordinate": args.coordinate_tol, "confidence": args.confidence_tol}
    details = [compare_pair(query, references.get(identity), candidates.get(identity), tol) for identity, query in queries.items()]
    counts = defaultdict(Counter)
    for row in details: counts[row["service"]][row["category"]] += 1
    summary = {service: {"count": sum(values.values()), **{key: {"count": values.get(key, 0), "ratio": values.get(key, 0) / max(1, sum(values.values()))} for key in ("consistent", "equivalent", "inconsistent", "error")}} for service, values in counts.items()}
    os.makedirs(args.out_dir, exist_ok=True)
    report = {"tolerances": tol, "summary": summary, "details": details}
    with open(os.path.join(args.out_dir, "report.json"), "w", encoding="utf-8") as output: json.dump(report, output, ensure_ascii=False, indent=2)
    rows = "".join(f"<tr><td>{html.escape(row['id'])}</td><td>{html.escape(row['service'])}</td><td>{row['category']}</td><td><code>{html.escape(row['url'])}</code></td><td><pre>{html.escape(json.dumps(row['reference'], ensure_ascii=False))}</pre></td><td><pre>{html.escape(json.dumps(row['candidate'], ensure_ascii=False))}</pre></td><td>{html.escape('; '.join(row['differences']))}</td></tr>" for row in [item for item in details if item["category"] != "consistent"][:200])
    summary_html = "".join(f"<tr><td>{html.escape(service)}</td><td>{data['count']}</td>" + "".join(f"<td>{data[key]['count']} ({data[key]['ratio']:.1%})</td>" for key in ("consistent", "equivalent", "inconsistent", "error")) + "</tr>" for service, data in summary.items())
    page = "<!doctype html><meta charset=utf-8><title>Differential report</title><style>body{font:14px sans-serif;margin:2rem}table{border-collapse:collapse}td,th{border:1px solid #bbb;padding:.4rem;vertical-align:top}code,pre{white-space:pre-wrap;overflow-wrap:anywhere;max-width:28rem}</style><h1>Summary by service</h1><table><thead><tr><th>Service</th><th>Total</th><th>Consistent</th><th>Equivalent</th><th>Inconsistent</th><th>Error</th></tr></thead><tbody>" + summary_html + "</tbody></table><h2>Differences (first 200)</h2><table><thead><tr><th>ID</th><th>Service</th><th>Category</th><th>URL</th><th>Reference</th><th>Candidate</th><th>Differences</th></tr></thead><tbody>" + rows + "</tbody></table>"
    with open(os.path.join(args.out_dir, "report.html"), "w", encoding="utf-8") as output: output.write(page)


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    gen = sub.add_parser("gen")
    gen.add_argument("--bbox", required=True); gen.add_argument("--seed", type=int, required=True); gen.add_argument("--count", type=int, required=True)
    gen.add_argument("--services", default=",".join(SERVICES)); gen.add_argument("--profile", default="driving"); gen.add_argument("--out", required=True)
    run = sub.add_parser("run")
    run.add_argument("--data", required=True); run.add_argument("--algorithm", choices=("ch", "mld"), required=True); run.add_argument("--queries", required=True); run.add_argument("--out", required=True)
    comp = sub.add_parser("compare")
    for name in ("queries", "reference", "candidate", "out-dir"): comp.add_argument("--" + name, required=True)
    comp.add_argument("--abs-tol", type=float, default=0.1); comp.add_argument("--rel-tol", type=float, default=1e-6); comp.add_argument("--coordinate-tol", type=float, default=1e-6); comp.add_argument("--confidence-tol", type=float, default=1e-6)
    args = parser.parse_args()
    if args.command == "gen":
        generate(args)
    elif args.command == "compare":
        compare(args)
    else:
        raise ValueError("run requires the in-process MoonRoute service dispatcher, which is not available through the current public API")


if __name__ == "__main__":
    try: main()
    except (OSError, ValueError) as error:
        print(str(error), file=sys.stderr)
        raise SystemExit(2)
