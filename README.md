<div align="center">

# MoonRoute

**A routing engine for OpenStreetMap, written in MoonBit — native and WebAssembly from one codebase.**

[![CI](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml/badge.svg)](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml)
[![License: BSD-2-Clause](https://img.shields.io/badge/license-BSD--2--Clause-blue.svg)](LICENSE)
[![MoonBit](https://img.shields.io/badge/MoonBit-native%20%7C%20wasm--gc-2f7d6d.svg)](https://www.moonbitlang.com)

English · [简体中文](README.zh-CN.md)

<img src="assets/demo.gif" alt="Route queries on the Bremen road network" width="860">

</div>

## Core features

- **Map preprocessing** — reads OpenStreetMap PBF/XML, extracts the road network with Lua profiles (car, bicycle, foot) and builds Contraction Hierarchies (CH) or Multi-Level Dijkstra (MLD) routing data
- **Routing queries** — route with turn-by-turn instructions, distance/duration table, nearest road, map matching, trip planning and vector tiles
- **HTTP service** — `osrm-routed` serves the OSRM v5 HTTP API; data files are OSRM-compatible
- **Runs in the browser** — the same code compiles to WebAssembly (wasm-gc), with a JavaScript SDK
- **Pure MoonBit** — no C/C++ dependencies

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

## Acknowledgements and license

MoonRoute is a MoonBit implementation of [Project OSRM](https://github.com/Project-OSRM/osrm-backend) (v26.11.0) and follows its data formats, HTTP API and routing profiles. The Lua interpreter follows the semantics of the official [Lua 5.4](https://www.lua.org) implementation. Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright).

Released under the [BSD 2-Clause License](LICENSE).
