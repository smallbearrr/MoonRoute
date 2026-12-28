<div align="center">

# MoonRoute

**An OpenStreetMap routing engine written in MoonBit. One codebase runs natively and as WebAssembly.**

[![CI](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml/badge.svg)](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml)
[![License: BSD-2-Clause](https://img.shields.io/badge/license-BSD--2--Clause-blue.svg)](LICENSE)
[![mooncakes](https://img.shields.io/badge/mooncakes-smallbearrr%2Fmoonroute-2f7d6d.svg)](https://mooncakes.io/docs/smallbearrr/moonroute)

English · [简体中文](README.zh-CN.md)

<img src="assets/demo.gif" alt="Route queries on the Bremen road network" width="860">

</div>

## Goal

MoonRoute is a complete road routing engine implemented in MoonBit. It starts from raw OpenStreetMap data, preprocesses it, and answers queries such as "how do I get from A to B". It is compatible with [OSRM](https://github.com/Project-OSRM/osrm-backend) v26.11.0: the data files, HTTP API and vehicle profiles are the same, so existing OSRM clients work unchanged.

Core features:

1. **Turn OSM maps into a routable network.** Reads PBF or XML maps, uses a Lua profile (car, bicycle, foot) to select usable roads and compute travel times, then preprocesses the network for CH or MLD. CH answers queries faster; MLD re-weights faster after traffic changes.
2. **Query the network.** Routes with turn-by-turn instructions, duration/distance matrices, nearest road, GPS trace matching, multi-stop trips, and vector tiles.
3. **Serve it over HTTP.** `osrm-routed` provides the OSRM v5 HTTP API.
4. **Run in the browser and Node.js.** The same code compiles to WebAssembly (wasm-gc) with a JavaScript SDK; queries run locally.
5. **Pure MoonBit.** No C/C++ libraries: OSM parsing, decompression, serialization and the Lua interpreter are all written in MoonBit.

## Installation

Requirements are Linux or macOS, a MoonBit toolchain with `moonc >= 1.0.0-rc3`, and Node.js 24 or newer for the JavaScript SDK. The commands below install the official toolchain, verify the compiler floor, and build the native command-line tools.

```bash
# 1. Install MoonBit 1.0.0-rc3 or a newer toolchain
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s -- 1.0.0-rc3+59b6157b9
export PATH="$HOME/.moon/bin:$PATH"
moon version --all        # confirm moonc is v1.0.0-rc3 or newer or newer

# 2. Get the source and build the command-line tools
git clone https://github.com/smallbearrr/MoonRoute.git
cd MoonRoute
moon update
moon build --target native --release
```

The repository is organized by responsibility. `src/` contains the routing engine and public runtime APIs, `lib/` contains reusable parsing and serialization components, `cmd/` contains the executable tools, `profiles/` contains vehicle profiles, `sdk/` contains the JavaScript SDK, `demo/` contains the browser sample, `test/` contains unit and integration tests, and `.github/workflows/ci.yml` defines the continuous integration checks.

Binaries are written to `_build/native/release/build/cmd/<tool>/<tool>.exe`:

| Tool | Purpose |
| --- | --- |
| `osrm-extract` | Read an OSM map and build the road network with a profile |
| `osrm-contract` | CH preprocessing |
| `osrm-partition` / `osrm-customize` | MLD preprocessing: partitioning and weights |
| `osrm-routed` | HTTP query server |
| `osrm-datastore` | Load data into shared memory for several server processes |
| `osrm-components` | Export the connected components of the network |

To use MoonRoute as a MoonBit library, add it from [mooncakes.io](https://mooncakes.io/docs/smallbearrr/moonroute):

```bash
moon add smallbearrr/moonroute
```

## Usage

### 1. Preprocess a map

```bash
B=_build/native/release/build/cmd
# Extract; -p selects the profile: profiles/car.lua, bicycle.lua, foot.lua
$B/osrm-extract/osrm-extract.exe -p profiles/car.lua map.osm.pbf     # writes map.osrm.*

# Then either
$B/osrm-contract/osrm-contract.exe map.osrm                           # CH
$B/osrm-partition/osrm-partition.exe map.osrm && \
$B/osrm-customize/osrm-customize.exe map.osrm                         # MLD
```

`osrm-contract` and `osrm-customize` accept `--segment-speed-file` and `--turn-penalty-file` to update travel times from live traffic.

### 2. Start the server

```bash
$B/osrm-routed/osrm-routed.exe map.osrm                      # CH, listens on 0.0.0.0:5000
$B/osrm-routed/osrm-routed.exe map.osrm --algorithm MLD -i 127.0.0.1 -p 5000
```

Common options: `-a/--algorithm CH|MLD`, `-i/--ip`, `-p/--port`, and request limits such as `--max-table-size` and `--max-matching-size`.

### 3. HTTP API

Requests take the form `/{service}/v1/{profile}/{lon,lat;lon,lat...}?options`, as in OSRM v5:

| Service | Purpose | Example |
| --- | --- | --- |
| `route` | Route between two or more points | `/route/v1/driving/7.4197,43.7319;7.4280,43.7385?steps=true` |
| `table` | Duration (distance) matrix | `/table/v1/driving/7.4197,43.7319;7.4280,43.7385;7.4160,43.7270` |
| `nearest` | Nearest roads to a point | `/nearest/v1/driving/7.4197,43.7319?number=2` |
| `match` | Snap a GPS trace to roads | `/match/v1/driving/7.4197,43.7319;7.4210,43.7325;7.4225,43.7333` |
| `trip` | Shortest trip through several points | `/trip/v1/driving/7.4197,43.7319;7.4280,43.7385;7.4160,43.7270` |
| `tile` | Road network vector tiles (Mapbox Vector Tile, zoom ≥ 12) | `/tile/v1/driving/tile(68237,47795,17).mvt` |

### 4. From JavaScript

```bash
bash scripts/build-wasm.sh          # writes demo/moonroute.wasm
```

```js
import { readFile, readdir } from "node:fs/promises";
import { MoonRoute } from "./sdk/js/index.js";

const load = async (p) => { const b = await readFile(p); return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength); };

const engine = await MoonRoute.create(await load("demo/moonroute.wasm"));
for (const name of await readdir("data"))           // preprocessed map.osrm.* files
  if (name.startsWith("map.osrm")) await engine.loadFile(name, await load(`data/${name}`));
engine.open({ algorithm: "ch", path: "map.osrm" });
const r = engine.route({ coordinates: [[7.4197, 43.7319], [7.4280, 43.7385]], overview: false });
console.log(r.code, r.routes[0].distance, r.routes[0].duration);
```

The browser works the same way, with files read through `<input type="file">`; see `demo/` for a runnable page.

## Example: Monaco

Every output below comes from an actual run; following the steps should reproduce it.

```bash
curl -LO https://download.geofabrik.de/europe/monaco-latest.osm.pbf
$B/osrm-extract/osrm-extract.exe -p profiles/car.lua monaco-latest.osm.pbf   # about 1 s
$B/osrm-contract/osrm-contract.exe monaco-latest.osrm                         # about 0.2 s
$B/osrm-routed/osrm-routed.exe monaco-latest.osrm &
```

**Route**

```bash
curl "http://localhost:5000/route/v1/driving/7.4197,43.7319;7.4280,43.7385?overview=false"
```

```json
{"code":"Ok","routes":[{"distance":1321.3,"duration":134.1,"weight":136.2,"weight_name":"routability", ...}],
 "waypoints":[{"name":"Tunnel Serravalle", ...},{"name":"Place de l'Opéra", ...}]}
```

With `steps=true` you get turn-by-turn instructions:

| Maneuver | Road |
| --- | --- |
| depart (right) | Tunnel Serravalle |
| new name (straight) | Avenue du Port |
| new name (straight) | Boulevard Albert 1er |
| roundabout (slight right) | Avenue d'Ostende |
| exit roundabout (slight right) | Avenue d'Ostende |
| turn (right) | Avenue de Monte-Carlo |
| turn (slight right) | Place de l'Opéra |
| arrive | Place de l'Opéra |

**Duration matrix** (seconds)

```bash
curl "http://localhost:5000/table/v1/driving/7.4197,43.7319;7.4280,43.7385;7.4160,43.7270"
# "durations":[[0,134.1,171.8],[241.2,0,324.7],[172.5,232.7,0]]
```

**Nearest road**

```bash
curl "http://localhost:5000/nearest/v1/driving/7.4197,43.7319?number=2"
# Tunnel Serravalle, 5.67 m; Tunnel Serravalle, 13.21 m
```

**Trip**

```bash
curl "http://localhost:5000/trip/v1/driving/7.4197,43.7319;7.4280,43.7385;7.4160,43.7270"
# "code":"Ok", trips[0]: distance 5633, duration 631.3
```

With MLD (`osrm-partition` + `osrm-customize`, `osrm-routed --algorithm MLD`) every query above returns identical results. The JavaScript SDK returns `Ok 1321.3 134.1` on the same data.

## Tests and continuous integration

Run the core test suite for both supported runtime targets:

```bash
moon fmt --check
moon check --target native
moon test --target native
moon check --target wasm-gc
moon test --target wasm-gc
```

On every push and pull request, [CI](.github/workflows/ci.yml) runs the format check, interface generation, native and wasm-gc checks and tests, the JavaScript SDK smoke test, the browser WebAssembly smoke test, FlatBuffers binding generation, and OSRM's Cucumber behaviour suites for both CH and MLD through `scripts/ci-cucumber.sh`.

## Acknowledgements and license

MoonRoute is a MoonBit implementation of [Project OSRM](https://github.com/Project-OSRM/osrm-backend) (v26.11.0) and keeps its data formats, HTTP API and vehicle profiles. The Lua interpreter follows the semantics of the official [Lua 5.4](https://www.lua.org). Released under the [BSD 2-Clause License](LICENSE), the same license as OSRM. Third-party parts keep their own licenses, listed in [THIRD_PARTY_NOTICES](THIRD_PARTY_NOTICES):

- The Lua interpreter in `lib/lua` is derived from Lua 5.4.7, Copyright (C) 1994-2024 Lua.org, PUC-Rio, under the MIT license ([lib/lua/LICENSE](lib/lua/LICENSE)).
- The test map `src/osrm_extract/testdata/monaco.osm.pbf` is © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) and available under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/) ([notice](src/osrm_extract/testdata/NOTICE)). Map data you download from OpenStreetMap is under the same license.
