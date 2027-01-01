<div align="center">

# MoonRoute

**An OpenStreetMap routing engine built primarily in MoonBit, with native and WebAssembly targets.**

[![CI](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml/badge.svg)](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml)
[![License: BSD-2-Clause](https://img.shields.io/badge/license-BSD--2--Clause-blue.svg)](LICENSE)
[![mooncakes](https://img.shields.io/badge/mooncakes-smallbearrr%2Fmoonroute-2f7d6d.svg)](https://mooncakes.io/docs/smallbearrr/moonroute)

English · [简体中文](README.zh-CN.md)

<img src="assets/demo.gif" alt="Route queries on the Bremen road network" width="860">

</div>

## Goal

MoonRoute turns raw OpenStreetMap data into a routable graph and answers queries such as “How do I get from A to B?” It is based on [Project OSRM](https://github.com/Project-OSRM/osrm-backend) v26.11.0 and implements the OSRM v5 HTTP endpoints listed below. It uses Lua vehicle profiles and can produce the `.osrm.*` data files needed by its own query engine.

Core features:

1. **Turn OSM maps into a routable network.** Reads PBF or XML maps, uses a Lua profile (car, bicycle, foot) to select usable roads and compute travel times, then preprocesses the network for CH or MLD. CH answers queries faster; MLD re-weights faster after traffic changes.
2. **Query the network.** Routes with turn-by-turn instructions, duration/distance matrices, nearest road, GPS trace matching, multi-stop trips, and vector tiles.
3. **Serve it over HTTP.** `osrm-routed` provides the OSRM v5 HTTP API.
4. **Run in the browser and Node.js.** The same code compiles to WebAssembly (wasm-gc) with a JavaScript SDK; queries run locally.

### Implementation and language mix

MoonBit is the primary implementation language. It powers road-network construction, CH and MLD routing, OSM PBF and XML parsing, DEFLATE decompression, FlatBuffers serialization, and the Lua interpreter. On native targets, [C FFI stubs](lib/sys/moon.pkg) connect MoonBit code to operating-system facilities such as file I/O, memory mapping, shared memory, and worker processes.

The repository also contains JavaScript for the SDK and browser demo, Lua for vehicle profiles and interpreter fixtures, and Gherkin and JavaScript for end-to-end tests. Python and shell scripts support development and testing.

## Installation

Requirements are Linux or macOS, a MoonBit toolchain with `moonc >= 1.0.0-rc3`, and Node.js 24 or newer for the JavaScript SDK. The commands below install the official toolchain, verify the compiler floor, and build the native command-line tools.

```bash
# 1. Install MoonBit 1.0.0-rc3 or a newer toolchain
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s -- 1.0.0-rc3+59b6157b9
export PATH="$HOME/.moon/bin:$PATH"
moon version --all        # confirm moonc is v1.0.0-rc3 or newer

# 2. Get the source and build the command-line tools
git clone https://github.com/smallbearrr/MoonRoute.git
cd MoonRoute
moon update
moon build --target native --release
```

The repository is organized by responsibility. `src/` contains the routing engine and public runtime APIs, `lib/` contains reusable components and the native platform layer, `cmd/` contains the command-line tools, and `profiles/` contains vehicle profiles. The JavaScript SDK and browser demo live in `sdk/` and `demo/`. MoonBit tests live alongside their packages and in `test/`; Cucumber scenarios live in `features/`.

Binaries are written to `_build/native/release/build/cmd/<tool>/<tool>.exe`:

| Tool | Purpose |
| --- | --- |
| `osrm-extract` | Read an OSM map and build the road network with a profile |
| `osrm-contract` | CH preprocessing |
| `osrm-partition` / `osrm-customize` | MLD preprocessing: partitioning and weights |
| `osrm-routed` | HTTP query server |
| `osrm-datastore` | Load data into shared memory for several server processes |
| `osrm-components` | Export the connected components of the network |

MoonRoute is published on [mooncakes.io](https://mooncakes.io/docs/smallbearrr/moonroute), including [version 0.1.1](https://mooncakes.io/docs/smallbearrr/moonroute/0.1.1). To use it as a MoonBit library:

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

After building the native tools, run these commands from the repository root. This uses the checked-in Monaco map that CI also uses; no map download is needed. The output goes into a temporary directory.

```bash
B=_build/native/release/build/cmd
MAP=$(mktemp -d)/map
"$B/osrm-extract/osrm-extract.exe" -p profiles/car.lua src/osrm_extract/testdata/monaco.osm.pbf -o "$MAP"
"$B/osrm-contract/osrm-contract.exe" "$MAP"
"$B/osrm-routed/osrm-routed.exe" "$MAP" -i 127.0.0.1 -p 5000
```

Leave the server running and send the requests below from a second terminal. Look for `"code": "Ok"` and a nonempty result; the numerical values shown are examples, not pass/fail criteria.

**Route**

```bash
curl "http://localhost:5000/route/v1/driving/7.4197,43.7319;7.4280,43.7385?overview=false"
```

```json
{"code":"Ok","routes":[{"distance":1321.3,"duration":134.1,"weight":136.2,"weight_name":"routability"}],
 "waypoints":[{"name":"Tunnel Serravalle"},{"name":"Place de l'Opéra"}]}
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

The same requests can be used with an MLD-preprocessed graph (`osrm-partition` + `osrm-customize`, then `osrm-routed --algorithm MLD`). CI also preprocesses this map and runs a route query through the JavaScript SDK and WebAssembly module using [`scripts/ci-wasm-smoke.sh`](scripts/ci-wasm-smoke.sh).

## Tests and continuous integration

Run the core test suite for both supported runtime targets:

```bash
moon fmt --check
moon check --target native
moon test --target native
moon check --target wasm-gc
moon test --target wasm-gc
```

On pull requests and pushes to `main`, [CI](.github/workflows/ci.yml) runs format checks, interface generation, native and wasm-gc checks and tests, native release builds, SDK and WebAssembly smoke tests, FlatBuffers binding generation, and OSRM's Cucumber behaviour suites for both CH and MLD through `scripts/ci-cucumber.sh`.

## Acknowledgements and license

MoonRoute draws on [Project OSRM](https://github.com/Project-OSRM/osrm-backend) v26.11.0 and is released under the [BSD 2-Clause License](LICENSE), which retains the Project OSRM copyright notice. The Lua interpreter follows [Lua 5.4](https://www.lua.org). Third-party components and data retain their own licenses; see [THIRD_PARTY_NOTICES](THIRD_PARTY_NOTICES):

- The Lua interpreter in `lib/lua` is derived from Lua 5.4.7, Copyright (C) 1994-2024 Lua.org, PUC-Rio, under the MIT license ([lib/lua/LICENSE](lib/lua/LICENSE)).
- The test map `src/osrm_extract/testdata/monaco.osm.pbf` is © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) and available under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/) ([notice](src/osrm_extract/testdata/NOTICE)). Map data you download from OpenStreetMap is under the same license.
