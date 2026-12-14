<div align="center">

# MoonRoute

**用 MoonBit 编写的 OpenStreetMap 路径规划引擎，一份代码同时运行在 native 与 WebAssembly。**

[![CI](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml/badge.svg)](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml)
[![License: BSD-2-Clause](https://img.shields.io/badge/license-BSD--2--Clause-blue.svg)](LICENSE)
[![MoonBit](https://img.shields.io/badge/MoonBit-native%20%7C%20wasm--gc-2f7d6d.svg)](https://www.moonbitlang.com)

[English](README.md) · 简体中文

<img src="assets/demo.gif" alt="在不来梅路网上查询路线" width="860">

</div>

## 功能意义

- **路径规划是基础设施。** 地图导航、物流配送、网约车、出行分析，都要在真实路网上快速算出最短路和行程时间。主流的开源引擎都是大型 C++ 系统，部署重，也很难放进浏览器或资源受限的环境。
- **完整的引擎，不是算法演示。** 从读取 OpenStreetMap 原始数据、用 Lua 车辆配置提取路网，到用收缩层次（CH）或多层 Dijkstra（MLD）预处理，再到路线、距离矩阵、最近道路、轨迹匹配、多点行程和矢量瓦片查询，全链路都用 MoonBit 实现。数据文件、HTTP API 和 Lua 配置与 [OSRM](https://github.com/Project-OSRM/osrm-backend) 兼容，现有的客户端和工具链不用改就能接上。
- **一份代码，两种运行方式。** 编译成 native，作为多线程 HTTP 服务提供查询；编译成 WebAssembly，在浏览器里完全本地算路，地图数据和位置信息都不出设备，适合离线、弱网和注重隐私的场景。
- **MoonBit 上的大型系统软件。** 约 18 万行 MoonBit、60 多个包，其中一批基础库可以单独复用：OSM PBF/XML 读取、DEFLATE 解压、FlatBuffers、tar，以及一个 Lua 5.4 解释器。

## 特性

- **预处理：** `osrm-extract`、`osrm-contract`（CH）、`osrm-partition` + `osrm-customize`（MLD）、`osrm-datastore`、`osrm-components`
- **查询：** 路线（含逐路口导航指引）、距离矩阵、最近道路、轨迹匹配、多点行程和矢量瓦片，由 `osrm-routed` 按 OSRM v5 HTTP API 提供
- **车辆配置：** 汽车、自行车、步行三套 Lua 配置，由内置的 Lua 5.4 解释器执行
- **后端：** native 与 wasm-gc；WebAssembly 版本附带 JavaScript SDK（`sdk/js`）和演示页（`demo/`）
- **无外部依赖：** 不依赖任何 C/C++ 库，解析、解压和序列化全部用 MoonBit 实现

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

## 项目结构

| 路径 | 内容 |
| --- | --- |
| `cmd/` | 命令行工具：extract、contract、partition、customize、routed、datastore、components |
| `src/` | 引擎本体：数据提取、建图、CH/MLD 预处理、路由算法、导航指引、轨迹匹配、HTTP API、WebAssembly API |
| `lib/` | 可单独复用的基础库：OSM PBF/XML、DEFLATE、FlatBuffers、tar、Lua 5.4、HTTP、命令行解析、几何、系统接口 |
| `profiles/` | Lua 车辆配置 |
| `sdk/js/`、`demo/` | WebAssembly 版本的 JavaScript SDK 和浏览器演示 |
| `features/`、`test/` | 场景测试和测试数据 |

## 致谢与许可

MoonRoute 是 [Project OSRM](https://github.com/Project-OSRM/osrm-backend)（v26.11.0）的 MoonBit 实现，沿用其数据格式、HTTP API 和车辆配置。Lua 解释器遵循官方 [Lua 5.4](https://www.lua.org) 的语义。地图数据 © [OpenStreetMap 贡献者](https://www.openstreetmap.org/copyright)。

以 [BSD 2-Clause 许可证](LICENSE) 发布。
