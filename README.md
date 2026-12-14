<div align="center">

# MoonRoute

**A routing engine for OpenStreetMap, written in MoonBit — native and WebAssembly from one codebase.**

[![CI](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml/badge.svg)](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml)
[![License: BSD-2-Clause](https://img.shields.io/badge/license-BSD--2--Clause-blue.svg)](LICENSE)
[![MoonBit](https://img.shields.io/badge/MoonBit-native%20%7C%20wasm--gc-2f7d6d.svg)](https://www.moonbitlang.com)

English · [简体中文](README.zh-CN.md)

<img src="assets/demo.gif" alt="Route queries on the Bremen road network" width="860">

</div>

## Why MoonRoute

- **Routing is infrastructure.** Navigation, delivery, ride-hailing and mobility analytics all depend on fast shortest-path and travel-time queries over real road networks. The established open-source engines are large C++ systems that are heavy to deploy and hard to bring to the browser or other constrained environments.
- **A complete engine, not an algorithm demo.** MoonRoute covers the whole pipeline in MoonBit: reading raw OpenStreetMap data, extracting the road graph with Lua vehicle profiles, preprocessing with Contraction Hierarchies (CH) or Multi-Level Dijkstra (MLD), and answering route, table, nearest, match, trip and tile queries. Data files, the HTTP API and the Lua profiles are compatible with [OSRM](https://github.com/Project-OSRM/osrm-backend), so existing clients and tooling work unchanged.
- **One codebase, two runtimes.** Compiled to native code it serves queries as a multi-threaded HTTP service; compiled to WebAssembly it routes entirely inside the browser, so map data and locations never leave the device — useful offline, on weak networks, or wherever privacy matters.
- **A large system on MoonBit.** About 180k lines of MoonBit across 60+ packages, including standalone libraries that are useful on their own: OSM PBF/XML readers, a DEFLATE decoder, FlatBuffers, tar, and a Lua 5.4 interpreter.

## Features

- **Preprocessing:** `osrm-extract`, `osrm-contract` (CH), `osrm-partition` + `osrm-customize` (MLD), `osrm-datastore`, `osrm-components`
- **Queries:** route (with turn-by-turn guidance), table, nearest, match, trip and vector tiles, served by `osrm-routed` over the OSRM v5 HTTP API
- **Profiles:** car, bicycle and foot Lua profiles, executed by a built-in Lua 5.4 interpreter
- **Backends:** native and wasm-gc; the WebAssembly build ships with a JavaScript SDK (`sdk/js`) and a demo page (`demo/`)
- **Self-contained:** no C/C++ dependencies — parsing, decompression and serialization are all implemented in MoonBit

## Quick start

Install the MoonBit toolchain and build the command-line tools:

```bash
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s -- 1.0.0-rc2+ca74ebe6d
moon update
moon build --target native --release
B=_build/native/release/build/cmd
```

Preprocess a map (Monaco from [Geofabrik](https://download.geofabrik.de/europe.html)) and start the server:

```bash
curl -LO https://download.geofabrik.de/europe/monaco-latest.osm.pbf
$B/osrm-extract/osrm-extract.exe -p profiles/car.lua monaco-latest.osm.pbf
$B/osrm-contract/osrm-contract.exe monaco-latest.osrm
$B/osrm-routed/osrm-routed.exe monaco-latest.osrm
```

Query a route:

```bash
curl "http://localhost:5000/route/v1/driving/7.4197,43.7319;7.4280,43.7385?overview=false"
```

To use MLD instead of CH, replace the contract step with `osrm-partition` and `osrm-customize`, then start `osrm-routed` with `--algorithm MLD`.

## Project layout

| Path | Contents |
| --- | --- |
| `cmd/` | Command-line tools: extract, contract, partition, customize, routed, datastore, components |
| `src/` | The engine: extraction, graph building, CH/MLD preprocessing, routing algorithms, guidance, map matching, HTTP API, WebAssembly API |
| `lib/` | Standalone libraries: OSM PBF/XML, DEFLATE, FlatBuffers, tar, Lua 5.4, HTTP, CLI, geometry, system |
| `profiles/` | Lua routing profiles |
| `sdk/js/`, `demo/` | JavaScript SDK and browser demo for the WebAssembly build |
| `features/`, `test/` | Scenario tests and test data |

## Acknowledgements and license

MoonRoute is a MoonBit implementation of [Project OSRM](https://github.com/Project-OSRM/osrm-backend) (v26.11.0) and follows its data formats, HTTP API and routing profiles. The Lua interpreter follows the semantics of the official [Lua 5.4](https://www.lua.org) implementation. Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright).

Released under the [BSD 2-Clause License](LICENSE).
