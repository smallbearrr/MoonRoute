<div align="center">

# MoonRoute

**用 MoonBit 编写的 OpenStreetMap 路径规划引擎，一份代码同时运行在 native 与 WebAssembly。**

[![CI](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml/badge.svg)](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml)
[![License: BSD-2-Clause](https://img.shields.io/badge/license-BSD--2--Clause-blue.svg)](LICENSE)
[![MoonBit](https://img.shields.io/badge/MoonBit-native%20%7C%20wasm--gc-2f7d6d.svg)](https://www.moonbitlang.com)

[English](README.md) · 简体中文

<img src="assets/demo.gif" alt="在不来梅路网上查询路线" width="860">

</div>

## 核心功能

1. **把 OSM 地图变成可查询的路网。** 读入 OpenStreetMap 的 PBF 或 XML 文件，按 Lua 配置（汽车、自行车、步行）挑出能走的路、算出每段路的通行时间，再预处理成 CH 或 MLD 格式。CH 查询更快；MLD 在路况变化后重算更快。
2. **在路网上做查询。** 给起点和终点，返回路线和逐路口的导航指引。也能算多点之间的时间、距离矩阵，找最近的道路，把 GPS 轨迹匹配到道路上，规划多点行程，输出矢量瓦片。
3. **以 HTTP 服务对外提供。** `osrm-routed` 用的是 OSRM v5 的 HTTP 接口，数据文件格式也和 OSRM 一样，现有的 OSRM 客户端不用改就能接上。
4. **能在浏览器里跑。** 同一份代码编译成 WebAssembly（wasm-gc），配一个 JavaScript SDK。地图数据载入浏览器后，查询全在本地完成，不用连服务器。
5. **只用 MoonBit。** 不依赖任何 C/C++ 库，OSM 解析、解压、序列化和 Lua 解释器都是 MoonBit 写的。

## 快速上手

安装 MoonBit 工具链并编译命令行工具：

```bash
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s -- 1.0.0-rc2+ca74ebe6d
moon update
moon build --target native --release
B=_build/native/release/build/cmd
```

预处理一张地图（摩纳哥，来自 [Geofabrik](https://download.geofabrik.de/europe.html)）并启动服务：

```bash
curl -LO https://download.geofabrik.de/europe/monaco-latest.osm.pbf
$B/osrm-extract/osrm-extract.exe -p profiles/car.lua monaco-latest.osm.pbf
$B/osrm-contract/osrm-contract.exe monaco-latest.osrm
$B/osrm-routed/osrm-routed.exe monaco-latest.osrm
```

查询一条路线：

```bash
curl "http://localhost:5000/route/v1/driving/7.4197,43.7319;7.4280,43.7385?overview=false"
```

改用 MLD 时，把 contract 一步换成 `osrm-partition` 和 `osrm-customize`，再用 `--algorithm MLD` 启动 `osrm-routed`。

## 致谢与许可

MoonRoute 是 [Project OSRM](https://github.com/Project-OSRM/osrm-backend)（v26.11.0）的 MoonBit 实现，沿用其数据格式、HTTP API 和车辆配置。Lua 解释器遵循官方 [Lua 5.4](https://www.lua.org) 的语义。地图数据 © [OpenStreetMap 贡献者](https://www.openstreetmap.org/copyright)。

以 [BSD 2-Clause 许可证](LICENSE) 发布。
