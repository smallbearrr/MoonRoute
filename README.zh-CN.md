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

- **地图预处理**：读取 OpenStreetMap PBF/XML，用 Lua 配置（汽车、自行车、步行）提取路网，生成 CH 或 MLD 路由数据
- **路径查询**：路线（含逐路口导航指引）、距离/时间矩阵、最近道路、轨迹匹配、多点行程、矢量瓦片
- **HTTP 服务**：`osrm-routed` 提供 OSRM v5 HTTP API，数据文件与 OSRM 兼容
- **浏览器运行**：同一份代码可编译为 WebAssembly（wasm-gc），附带 JavaScript SDK
- **纯 MoonBit**：不依赖任何 C/C++ 库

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
