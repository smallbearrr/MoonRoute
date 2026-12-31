<div align="center">

# MoonRoute

**用 MoonBit 编写的 OpenStreetMap 路径规划引擎，一份代码同时运行在 native 与 WebAssembly。**

[![CI](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml/badge.svg)](https://github.com/smallbearrr/MoonRoute/actions/workflows/ci.yml)
[![License: BSD-2-Clause](https://img.shields.io/badge/license-BSD--2--Clause-blue.svg)](LICENSE)
[![mooncakes](https://img.shields.io/badge/mooncakes-smallbearrr%2Fmoonroute-2f7d6d.svg)](https://mooncakes.io/docs/smallbearrr/moonroute)

[English](README.md) · 简体中文

<img src="assets/demo.gif" alt="在不来梅路网上查询路线" width="860">

</div>

## 项目目标

MoonRoute 要用 MoonBit 完整实现一套道路路径规划引擎：从 OpenStreetMap 原始地图出发，经过预处理，最后回答「从 A 到 B 怎么走」这类查询。它和 [OSRM](https://github.com/Project-OSRM/osrm-backend) v26.11.0 保持兼容，数据文件、HTTP 接口和车辆配置都相同，现有的 OSRM 客户端可以直接接入。

核心功能：

1. **把 OSM 地图变成可查询的路网。** 读入 PBF 或 XML 地图，按 Lua 配置（汽车、自行车、步行）挑出能走的路、算出每段路的通行时间，再预处理成 CH 或 MLD 格式。CH 查询更快；MLD 在路况变化后重算更快。
2. **在路网上做查询。** 路线和逐路口导航、多点时间距离矩阵、最近道路、GPS 轨迹匹配、多点行程规划、矢量瓦片。
3. **以 HTTP 服务对外提供。** `osrm-routed` 提供 OSRM v5 HTTP 接口。
4. **能在浏览器和 Node.js 里跑。** 同一份代码编译成 WebAssembly（wasm-gc），配一个 JavaScript SDK，查询在本地完成。
5. **只用 MoonBit。** 不依赖 C/C++ 库，OSM 解析、解压、序列化和 Lua 解释器都是 MoonBit 写的。

## 安装

环境要求为 Linux 或 macOS、`moonc >= 1.0.0-rc3` 的 MoonBit 工具链，以及 Node.js 24 或更新版本（仅 JavaScript SDK 需要）。下面的命令安装官方工具链，检查编译器版本下限，并编译 native 命令行工具。

```bash
# 1. 安装 MoonBit 1.0.0-rc3 或更新版本
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s -- 1.0.0-rc3+59b6157b9
export PATH="$HOME/.moon/bin:$PATH"
moon version --all        # 确认 moonc 为 v1.0.0-rc3 或更新版本

# 2. 获取源码并编译命令行工具
git clone https://github.com/smallbearrr/MoonRoute.git
cd MoonRoute
moon update
moon build --target native --release
```

仓库按职责组织。`src/` 存放路径规划引擎和运行时 API，`lib/` 存放可复用的解析和序列化组件，`cmd/` 存放可执行工具，`profiles/` 存放车辆配置，`sdk/` 存放 JavaScript SDK，`demo/` 存放浏览器示例，`test/` 存放单元测试和集成测试，`.github/workflows/ci.yml` 定义持续集成检查。

编译产物在 `_build/native/release/build/cmd/<工具名>/<工具名>.exe`：

| 工具 | 作用 |
| --- | --- |
| `osrm-extract` | 读 OSM 地图，按配置文件生成路网 |
| `osrm-contract` | CH 预处理 |
| `osrm-partition` / `osrm-customize` | MLD 预处理：分区、计算权重 |
| `osrm-routed` | HTTP 查询服务 |
| `osrm-datastore` | 把数据载入共享内存，供多个服务进程共用 |
| `osrm-components` | 输出路网的连通分量 |

作为 MoonBit 库使用时，可以从 [mooncakes.io](https://mooncakes.io/docs/smallbearrr/moonroute) 引入：

```bash
moon add smallbearrr/moonroute
```

## 使用方法

### 1. 预处理地图

```bash
B=_build/native/release/build/cmd
# 提取路网；-p 选择配置：profiles/car.lua、bicycle.lua、foot.lua
$B/osrm-extract/osrm-extract.exe -p profiles/car.lua map.osm.pbf     # 生成 map.osrm.*

# 二选一
$B/osrm-contract/osrm-contract.exe map.osrm                           # CH
$B/osrm-partition/osrm-partition.exe map.osrm && \
$B/osrm-customize/osrm-customize.exe map.osrm                         # MLD
```

`osrm-contract` 和 `osrm-customize` 支持 `--segment-speed-file`、`--turn-penalty-file`，用来按实时路况更新通行时间。

### 2. 启动服务

```bash
$B/osrm-routed/osrm-routed.exe map.osrm                      # CH，监听 0.0.0.0:5000
$B/osrm-routed/osrm-routed.exe map.osrm --algorithm MLD -i 127.0.0.1 -p 5000
```

常用参数：`-a/--algorithm CH|MLD`，`-i/--ip`，`-p/--port`，`--max-table-size`、`--max-matching-size` 等请求上限。

### 3. HTTP 接口

请求格式为 `/{服务}/v1/{配置}/{经度,纬度;经度,纬度...}?参数`，与 OSRM v5 相同：

| 服务 | 作用 | 示例 |
| --- | --- | --- |
| `route` | 两点或多点之间的路线 | `/route/v1/driving/7.4197,43.7319;7.4280,43.7385?steps=true` |
| `table` | 多点之间的时间（距离）矩阵 | `/table/v1/driving/7.4197,43.7319;7.4280,43.7385;7.4160,43.7270` |
| `nearest` | 离一个点最近的道路 | `/nearest/v1/driving/7.4197,43.7319?number=2` |
| `match` | 把 GPS 轨迹匹配到道路上 | `/match/v1/driving/7.4197,43.7319;7.4210,43.7325;7.4225,43.7333` |
| `trip` | 经过多个点的最短行程 | `/trip/v1/driving/7.4197,43.7319;7.4280,43.7385;7.4160,43.7270` |
| `tile` | 路网矢量瓦片（Mapbox Vector Tile，缩放级别 ≥ 12） | `/tile/v1/driving/tile(68237,47795,17).mvt` |

### 4. 在 JavaScript 中使用

```bash
bash scripts/build-wasm.sh          # 生成 demo/moonroute.wasm
```

```js
import { readFile, readdir } from "node:fs/promises";
import { MoonRoute } from "./sdk/js/index.js";

const load = async (p) => { const b = await readFile(p); return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength); };

const engine = await MoonRoute.create(await load("demo/moonroute.wasm"));
for (const name of await readdir("data"))           // 预处理好的 map.osrm.* 文件
  if (name.startsWith("map.osrm")) await engine.loadFile(name, await load(`data/${name}`));
engine.open({ algorithm: "ch", path: "map.osrm" });
const r = engine.route({ coordinates: [[7.4197, 43.7319], [7.4280, 43.7385]], overview: false });
console.log(r.code, r.routes[0].distance, r.routes[0].duration);
```

浏览器里用法相同，文件通过 `<input type="file">` 读入；可运行的页面见 `demo/`。

## 示例：摩纳哥

下面每一步的输出都来自实际运行，照做应得到相同结果。

```bash
curl -LO https://download.geofabrik.de/europe/monaco-latest.osm.pbf
$B/osrm-extract/osrm-extract.exe -p profiles/car.lua monaco-latest.osm.pbf   # 约 1 秒
$B/osrm-contract/osrm-contract.exe monaco-latest.osrm                         # 约 0.2 秒
$B/osrm-routed/osrm-routed.exe monaco-latest.osrm &
```

**路线**

```bash
curl "http://localhost:5000/route/v1/driving/7.4197,43.7319;7.4280,43.7385?overview=false"
```

```json
{"code":"Ok","routes":[{"distance":1321.3,"duration":134.1,"weight":136.2,"weight_name":"routability", ...}],
 "waypoints":[{"name":"Tunnel Serravalle", ...},{"name":"Place de l'Opéra", ...}]}
```

加上 `steps=true` 得到逐路口导航：

| 动作 | 道路 |
| --- | --- |
| 出发（右） | Tunnel Serravalle |
| 直行，路名变为 | Avenue du Port |
| 直行，路名变为 | Boulevard Albert 1er |
| 进入环岛 | Avenue d'Ostende |
| 驶出环岛 | Avenue d'Ostende |
| 右转 | Avenue de Monte-Carlo |
| 稍向右转 | Place de l'Opéra |
| 到达 | Place de l'Opéra |

**时间矩阵**（秒）

```bash
curl "http://localhost:5000/table/v1/driving/7.4197,43.7319;7.4280,43.7385;7.4160,43.7270"
# "durations":[[0,134.1,171.8],[241.2,0,324.7],[172.5,232.7,0]]
```

**最近道路**

```bash
curl "http://localhost:5000/nearest/v1/driving/7.4197,43.7319?number=2"
# Tunnel Serravalle，5.67 米；Tunnel Serravalle，13.21 米
```

**多点行程**

```bash
curl "http://localhost:5000/trip/v1/driving/7.4197,43.7319;7.4280,43.7385;7.4160,43.7270"
# "code":"Ok"，trips[0]：distance 5633，duration 631.3
```

换成 MLD（`osrm-partition` + `osrm-customize`，`osrm-routed --algorithm MLD`）后，上面各查询结果完全相同。JavaScript SDK 在同一份数据上返回 `Ok 1321.3 134.1`。

## 测试与持续集成

可以在两个支持的运行目标上运行核心测试套件：

```bash
moon fmt --check
moon check --target native
moon test --target native
moon check --target wasm-gc
moon test --target wasm-gc
```

每次 push 和 pull request，[CI](.github/workflows/ci.yml) 都会执行格式检查、接口生成、native 与 wasm-gc 的检查和测试、JavaScript SDK 冒烟测试、浏览器 WebAssembly 冒烟测试、FlatBuffers 绑定生成，并通过 `scripts/ci-cucumber.sh` 在 CH 和 MLD 上各跑一遍 OSRM Cucumber 行为测试。

## 致谢与许可

MoonRoute 是 [Project OSRM](https://github.com/Project-OSRM/osrm-backend)（v26.11.0）的 MoonBit 实现，沿用其数据格式、HTTP API 和车辆配置。Lua 解释器遵循官方 [Lua 5.4](https://www.lua.org) 的语义。以 [BSD 2-Clause 许可证](LICENSE) 发布，与 OSRM 相同。第三方部分沿用各自的许可，清单见 [THIRD_PARTY_NOTICES](THIRD_PARTY_NOTICES)：

- `lib/lua` 中的 Lua 解释器源自 Lua 5.4.7，Copyright (C) 1994-2024 Lua.org, PUC-Rio，采用 MIT 许可（[lib/lua/LICENSE](lib/lua/LICENSE)）。
- 测试地图 `src/osrm_extract/testdata/monaco.osm.pbf` © [OpenStreetMap 贡献者](https://www.openstreetmap.org/copyright)，按 [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/) 提供（[声明](src/osrm_extract/testdata/NOTICE)）。从 OpenStreetMap 下载的地图数据同样适用该许可。
