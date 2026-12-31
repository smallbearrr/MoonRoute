// MoonRoute infrastructure, no OSRM source.

import { MoonRoute } from "../sdk/js/index.js";

const elements = Object.fromEntries(
  [...document.querySelectorAll("[id]")].map(element => [element.id, element]),
);
const canvas = elements.map;
const paint = canvas.getContext("2d");
const modes = {
  route: [2, "按行进顺序点击起点、途经点和终点。最后一点作为终点。"],
  table: [2, "至少选择两点。每个点同时作为矩阵的起点和终点。"],
  nearest: [1, "点击一处，查看最近的道路。"],
  match: [2, "按行进顺序点击至少两处，标记轨迹采样点。"],
  trip: [2, "选择要游览的位置，首点作为出发点。"],
};
const view = { x: 0, y: 0, scale: 1, width: 0, height: 0, ratio: 1, longitudeScale: 1 };
let engine;
let dataset;
let loading = false;
let currentMode = "route";
let points = [];
let roads = [];
let roadScreenCache = [];
let viewRevision = 0;
let roadCacheRevision = -1;
let resultLines = [];
let snappedPoints = [];
let drag;
let previewTimer;
let datasetVersion = 0;
let queryTimer;
let frame;

function describeError(error) {
  return error.code ? `${error.code} · ${error.message}` : error.message;
}

function message(target, text, error = false) {
  target.textContent = text;
  target.classList.toggle("error", error);
}

function project([longitude, latitude]) {
  return [
    (longitude - view.x) * view.scale * view.longitudeScale + view.width / 2,
    (view.y - latitude) * view.scale + view.height / 2,
  ];
}

function unproject(x, y) {
  return [
    view.x + (x - view.width / 2) / (view.scale * view.longitudeScale),
    view.y - (y - view.height / 2) / view.scale,
  ];
}

function clampCenter() {
  view.x = Math.max(-180, Math.min(view.x, 180));
  view.y = Math.max(-90, Math.min(view.y, 90));
}

function setRoads(nextRoads) {
  roads = nextRoads;
  roadCacheRevision = -1;
}

function cacheRoadProjection() {
  if (roadCacheRevision === viewRevision) return;
  roadScreenCache = roads.map(line => line.length < 2 ? [] : line.map(project));
  roadCacheRevision = viewRevision;
}

function pathLines(lines, color, width, projected = false) {
  paint.beginPath();
  for (const line of lines) {
    if (line.length < 2) continue;
    const first = projected ? line[0] : project(line[0]);
    paint.moveTo(first[0], first[1]);
    for (let index = 1; index < line.length; index += 1) {
      const point = projected ? line[index] : project(line[index]);
      paint.lineTo(point[0], point[1]);
    }
  }
  paint.strokeStyle = color;
  paint.lineWidth = width;
  paint.lineCap = "round";
  paint.lineJoin = "round";
  paint.stroke();
}

function pointLabel(index, mode = currentMode) {
  if (mode === "route") {
    if (index === 0) return "起点";
    if (index === points.length - 1) return "终点";
    return "途经点";
  }
  if (mode === "trip") return index === 0 ? "出发点" : "访问点";
  if (mode === "match") return `轨迹点 P${index + 1}`;
  if (mode === "nearest") return "查询点";
  return `点位 P${index + 1}`;
}

function draw() {
  frame = undefined;
  paint.setTransform(view.ratio, 0, 0, view.ratio, 0, 0);
  paint.clearRect(0, 0, view.width, view.height);
  cacheRoadProjection();
  pathLines(roadScreenCache, "#5d766e", 1, true);
  pathLines(resultLines, "#f9fbf7", 7);
  pathLines(resultLines, "#147868", 4);
  for (const point of snappedPoints) {
    paint.beginPath();
    paint.arc(...project(point), 4, 0, Math.PI * 2);
    paint.fillStyle = "#e4b94f";
    paint.fill();
  }
  for (const [index, point] of points.entries()) {
    const [x, y] = project(point);
    paint.beginPath();
    paint.arc(x, y, 9, 0, Math.PI * 2);
    paint.fillStyle = "#2e5a52";
    paint.fill();
    paint.strokeStyle = "#f9fbf7";
    paint.lineWidth = 2;
    paint.stroke();
    paint.font = "11px Atkinson Hyperlegible Next, system-ui, sans-serif";
    paint.textAlign = "center";
    paint.textBaseline = "middle";
    paint.fillStyle = "#f9fbf7";
    paint.fillText(`P${index + 1}`, x, y);
  }
}

function scheduleDraw() {
  if (frame === undefined) frame = requestAnimationFrame(draw);
}

function fitMap() {
  if (!dataset?.bounds) return;
  const [west, south, east, north] = dataset.bounds;
  view.x = (west + east) / 2;
  view.y = (south + north) / 2;
  view.longitudeScale = Math.max(0.05, Math.cos(view.y * Math.PI / 180));
  view.scale = 0.86 * Math.min(
    view.width / Math.max((east - west) * view.longitudeScale, 0.0001),
    view.height / Math.max(north - south, 0.0001),
  );
  viewChanged();
}

function viewChanged({ refreshNetwork = true } = {}) {
  viewRevision += 1;
  scheduleDraw();
  clearTimeout(previewTimer);
  previewTimer = undefined;
  if (!refreshNetwork || drag?.moved || !dataset?.bounds || !engine) return;
  const previewDataset = dataset;
  const previewVersion = datasetVersion;
  previewTimer = setTimeout(() => {
    previewTimer = undefined;
    if (previewVersion !== datasetVersion || dataset !== previewDataset || !dataset?.bounds) return;
    const [west, north] = unproject(0, 0);
    const [east, south] = unproject(view.width, view.height);
    const bbox = [
      Math.max(-180, west), Math.max(-90, south),
      Math.min(180, east), Math.min(90, north),
    ];
    try {
      const preview = engine.network(dataset.ready ? bbox : { path: dataset.path, bbox });
      if (previewVersion !== datasetVersion || dataset !== previewDataset) return;
      setRoads(preview.segments);
      elements["map-status"].textContent = preview.truncated
        ? `显示 ${roads.length.toLocaleString()} 条路段。放大可查看局部路网。`
        : `当前范围 · ${roads.length.toLocaleString()} 条路段`;
    } catch (error) {
      if (previewVersion !== datasetVersion || dataset !== previewDataset) return;
      setRoads([]);
      elements["map-status"].textContent = describeError(error);
    }
    scheduleDraw();
  }, 160);
}

function zoom(x, y, factor) {
  const [longitude, latitude] = unproject(x, y);
  view.scale = Math.max(0.2, Math.min(view.scale * factor, 5e7));
  const [shiftedLongitude, shiftedLatitude] = unproject(x, y);
  view.x += longitude - shiftedLongitude;
  view.y += latitude - shiftedLatitude;
  clampCenter();
  viewChanged();
}

function pan(dx, dy) {
  view.x -= dx / (view.scale * view.longitudeScale);
  view.y += dy / view.scale;
  clampCenter();
  viewChanged({ refreshNetwork: !drag?.moved });
}

function resizeCanvas() {
  const width = canvas.clientWidth;
  const height = canvas.clientHeight;
  const ratio = window.devicePixelRatio || 1;
  const firstSize = view.width === 0 || view.height === 0;
  const cssSizeChanged = width !== view.width || height !== view.height;
  const backingSizeChanged = Math.round(width * ratio) !== canvas.width
    || Math.round(height * ratio) !== canvas.height
    || ratio !== view.ratio;
  if (!cssSizeChanged && !backingSizeChanged) return;
  view.width = width;
  view.height = height;
  view.ratio = ratio;
  canvas.width = Math.round(width * ratio);
  canvas.height = Math.round(height * ratio);
  if (firstSize && dataset?.bounds) fitMap();
  else viewChanged({ refreshNetwork: cssSizeChanged });
}

let dprQuery;
function watchDevicePixelRatio() {
  if (dprQuery?.removeEventListener) dprQuery.removeEventListener("change", resizeForDpr);
  else dprQuery?.removeListener?.(resizeForDpr);
  dprQuery = matchMedia(`(resolution: ${window.devicePixelRatio || 1}dppx)`);
  if (dprQuery.addEventListener) dprQuery.addEventListener("change", resizeForDpr);
  else dprQuery.addListener?.(resizeForDpr);
}
function resizeForDpr() {
  resizeCanvas();
  watchDevicePixelRatio();
}
new ResizeObserver(resizeCanvas).observe(canvas);
watchDevicePixelRatio();

function clearLoadedDataset() {
  dataset = undefined;
  setRoads([]);
  points = [];
  resultLines = [];
  snappedPoints = [];
  elements.dataset.textContent = "数据载入失败";
  elements["map-empty"].hidden = false;
  elements["map-status"].textContent = "";
  elements.result.replaceChildren();
  elements.elapsed.textContent = "";
}

function datasetFiles(files) {
  const groups = new Map();
  for (const file of files) {
    const prefix = /^(.+\.osrm)(?:\..+)?$/.exec(file.name)?.[1];
    if (!prefix) continue;
    if (!groups.has(prefix)) groups.set(prefix, new Map());
    const group = groups.get(prefix);
    if (group.has(file.name)) throw new Error(`文件名重复 · ${file.name}`);
    group.set(file.name, file);
  }
  if (groups.size !== 1) throw new Error("请选择同一组 .osrm* 文件。");
  const [[path, group]] = groups;
  const isMld = ["partition", "cells", "cell_metrics", "mldgr"]
    .every(suffix => group.has(`${path}.${suffix}`));
  const algorithm = isMld ? "mld" : group.has(`${path}.hsgr`) ? "ch" : null;
  return { path, group, algorithm };
}

async function loadFiles(files) {
  if (loading || files.length === 0) return;
  clearTimeout(previewTimer);
  previewTimer = undefined;
  datasetVersion += 1;
  let selected;
  try {
    selected = datasetFiles(files);
  } catch (error) {
    message(elements["load-status"], describeError(error), true);
    return;
  }
  loading = true;
  elements.files.disabled = true;
  message(elements["load-status"], `准备读取 ${selected.group.size} 个文件…`);
  elements["engine-status"].textContent = "Local WebAssembly · 正在载入";
  try {
    engine ??= await MoonRoute.create(new URL("./moonroute.wasm", import.meta.url));
    engine.close();
    engine.clearFiles();
    dataset = undefined;
    setRoads([]);
    points = [];
    elements.dataset.textContent = "正在载入数据";
    elements["map-empty"].hidden = false;
    elements["map-status"].textContent = "";
    updateQuery();
    let loaded = 0;
    for (const file of selected.group.values()) {
      message(elements["load-status"], `读取文件 ${loaded + 1} / ${selected.group.size}`);
      await engine.loadFile(file.name, await file.arrayBuffer());
      loaded += 1;
    }

    const preview = engine.network({ path: selected.path });
    dataset = { path: selected.path, bounds: preview.bounds, ready: false };
    setRoads(preview.segments);
    elements["map-empty"].hidden = Boolean(preview.bounds);
    if (preview.bounds) fitMap();
    elements.dataset.textContent = selected.algorithm
      ? `${selected.path} · ${selected.algorithm.toUpperCase()}`
      : selected.path;
    if (!selected.algorithm) throw new Error("未找到完整的 CH 或 MLD 路由文件。");
    engine.open({ algorithm: selected.algorithm, path: selected.path });
    dataset.ready = true;
    elements["engine-status"].textContent = `Local WebAssembly · ${selected.algorithm.toUpperCase()} 已打开`;
    message(elements["load-status"], `已载入 ${loaded} 个文件`);
  } catch (error) {
    clearLoadedDataset();
    elements["engine-status"].textContent = "Local WebAssembly · 载入失败";
    message(elements["load-status"], describeError(error), true);
  } finally {
    loading = false;
    elements.files.disabled = false;
    elements.files.value = "";
    updateQuery();
  }
}

elements.files.addEventListener("change", () => loadFiles(elements.files.files));
const dropArea = elements["drop-area"];
for (const event of ["dragenter", "dragover"]) {
  dropArea.addEventListener(event, event => {
    event.preventDefault();
    dropArea.classList.add("dragging");
  });
}
dropArea.addEventListener("dragleave", event => {
  if (!dropArea.contains(event.relatedTarget)) dropArea.classList.remove("dragging");
});
dropArea.addEventListener("drop", event => {
  event.preventDefault();
  dropArea.classList.remove("dragging");
  loadFiles(event.dataTransfer.files);
});

function addPoint(x, y) {
  if (loading || !dataset?.ready || !dataset.bounds) return;
  const point = unproject(x, y);
  if (Math.abs(point[0]) > 180 || Math.abs(point[1]) > 90) return;
  if (currentMode === "nearest") points = [point];
  else points.push(point);
  updateQuery();
}

canvas.addEventListener("pointerdown", event => {
  if (event.button !== 0 || drag) return;
  drag = { id: event.pointerId, x: event.clientX, y: event.clientY, moved: false };
  canvas.setPointerCapture(event.pointerId);
});
canvas.addEventListener("pointermove", event => {
  if (drag?.id !== event.pointerId) return;
  const dx = event.clientX - drag.x;
  const dy = event.clientY - drag.y;
  if (!drag.moved && Math.hypot(dx, dy) < 4) return;
  drag = { id: drag.id, x: event.clientX, y: event.clientY, moved: true };
  canvas.classList.add("dragging");
  pan(dx, dy);
});
function releasePointer(event) {
  if (drag?.id !== event.pointerId) return;
  const click = event.type === "pointerup" && !drag.moved;
  const moved = drag.moved;
  drag = undefined;
  canvas.classList.remove("dragging");
  if (moved) viewChanged();
  if (click) {
    const rect = canvas.getBoundingClientRect();
    addPoint(event.clientX - rect.left, event.clientY - rect.top);
  }
}
for (const event of ["pointerup", "pointercancel", "lostpointercapture"]) {
  canvas.addEventListener(event, releasePointer);
}
canvas.addEventListener("wheel", event => {
  if (!dataset?.bounds) return;
  event.preventDefault();
  const rect = canvas.getBoundingClientRect();
  const delta = event.deltaMode === 1 ? event.deltaY * 16 : event.deltaY;
  zoom(event.clientX - rect.left, event.clientY - rect.top, Math.exp(-delta * 0.0015));
}, { passive: false });
canvas.addEventListener("keydown", event => {
  const keys = {
    ArrowLeft: () => pan(45, 0), ArrowRight: () => pan(-45, 0),
    ArrowUp: () => pan(0, 45), ArrowDown: () => pan(0, -45),
    "+": () => zoom(view.width / 2, view.height / 2, 1.5),
    "-": () => zoom(view.width / 2, view.height / 2, 1 / 1.5),
    Enter: () => addPoint(view.width / 2, view.height / 2),
  };
  if (dataset?.bounds && Object.hasOwn(keys, event.key)) {
    event.preventDefault();
    keys[event.key]();
  }
});
elements["zoom-in"].onclick = () => zoom(view.width / 2, view.height / 2, 1.5);
elements["zoom-out"].onclick = () => zoom(view.width / 2, view.height / 2, 1 / 1.5);
elements.fit.onclick = fitMap;

function showPoints(mode) {
  elements.points.replaceChildren();
  for (const [index, coordinate] of points.entries()) {
    const item = document.createElement("li");
    const role = document.createElement("span");
    role.className = "point-role";
    role.textContent = pointLabel(index, mode);
    const coordinateText = document.createElement("span");
    coordinateText.className = "point-coordinate";
    coordinateText.textContent = ` ${coordinate.map(value => value.toFixed(5)).join(", ")}`;
    const remove = document.createElement("button");
    remove.type = "button";
    remove.textContent = "×";
    remove.setAttribute("aria-label", `删除第 ${index + 1} 个点位`);
    remove.onclick = () => { points.splice(index, 1); updateQuery(); };
    item.append(role, coordinateText, " ", remove);
    elements.points.append(item);
  }
}

function resultText(text, error = false) {
  const paragraph = document.createElement("p");
  message(paragraph, text, error);
  elements.result.append(paragraph);
}

function formatDistance(distance) {
  return distance >= 1000 ? `${(distance / 1000).toFixed(2)} 公里` : `${distance.toFixed(1)} 米`;
}

function formatDuration(duration) {
  return duration >= 3600
    ? `${(duration / 3600).toFixed(1)} 小时`
    : `${(duration / 60).toFixed(1)} 分钟`;
}

function resultCard(route, title) {
  const card = document.createElement("article");
  card.className = "result-card";
  const heading = document.createElement("h3");
  heading.textContent = title;
  const metrics = document.createElement("div");
  metrics.className = "metric-grid";
  for (const [value, label] of [
    [formatDistance(route.distance), "距离"],
    [formatDuration(route.duration), "预计时间"],
  ]) {
    const metric = document.createElement("div");
    metric.className = "metric";
    const strong = document.createElement("strong");
    strong.textContent = value;
    const caption = document.createElement("span");
    caption.textContent = label;
    metric.append(strong, caption);
    metrics.append(metric);
  }
  card.append(heading, metrics);
  elements.result.append(card);
  return card;
}

function stepText(step, index) {
  const maneuver = step?.maneuver ?? {};
  const type = maneuver.type || "继续行驶";
  const modifier = maneuver.modifier ? ` ${maneuver.modifier}` : "";
  const roadName = step.name || step.ref || "未命名道路";
  const distance = Number.isFinite(step.distance) ? ` · ${formatDistance(step.distance)}` : "";
  return `${index + 1}. ${type}${modifier} · ${roadName}${distance}`;
}

function showSteps(route) {
  const steps = route?.legs?.flatMap(leg => Array.isArray(leg.steps) ? leg.steps : []) ?? [];
  if (steps.length === 0) return;
  const list = document.createElement("ol");
  list.className = "steps";
  for (const [index, step] of steps.entries()) {
    const item = document.createElement("li");
    item.textContent = stepText(step, index);
    list.append(item);
  }
  elements.result.append(list);
}

function matrix(title, values, decimals) {
  if (!values) return;
  const table = document.createElement("table");
  table.createCaption().textContent = title;
  const header = table.createTHead().insertRow();
  const addHeading = (row, text, scope) => {
    const cell = document.createElement("th");
    cell.scope = scope;
    cell.textContent = text;
    row.append(cell);
  };
  addHeading(header, "起 → 终", "col");
  values[0]?.forEach((_, column) => addHeading(header, `P${column + 1}`, "col"));
  const body = table.createTBody();
  values.forEach((rowValues, index) => {
    const row = body.insertRow();
    addHeading(row, `P${index + 1}`, "row");
    for (const value of rowValues) {
      row.insertCell().textContent = value === null ? "—" : value.toFixed(decimals);
    }
  });
  elements.result.append(table);
}

function showRoutes(routes, { title = "路线", steps = false } = {}) {
  for (const [index, route] of (routes ?? []).entries()) {
    if (route.geometry?.coordinates) resultLines.push(route.geometry.coordinates);
    resultCard(route, routes.length > 1 ? `${title} ${index + 1}` : title);
  }
  if (steps && routes?.[0]) showSteps(routes[0]);
}

function showTracepoints(tracepoints) {
  const matched = tracepoints.filter(point => point?.location).length;
  const unmatched = Math.max(0, points.length - matched);
  resultText(`匹配成功 ${matched} / ${points.length} · 未匹配 ${unmatched}`);
  const list = document.createElement("ul");
  list.className = "trace-status";
  tracepoints.forEach((point, index) => {
    const item = document.createElement("li");
    item.className = point?.location ? "matched" : "unmatched";
    item.textContent = point?.location ? `P${index + 1} 已匹配` : `P${index + 1} 未匹配`;
    list.append(item);
  });
  elements.result.append(list);
}

function query(mode) {
  const params = { coordinates: points, generate_hints: false };
  if (mode === "table") {
    const response = engine.table({ ...params, annotations: ["duration", "distance"] });
    resultText(`行列对应左侧点位。P1 至 P${points.length} 表示输入顺序。`);
    matrix("时间（秒）", response.durations, 1);
    matrix("距离（米）", response.distances, 0);
    return;
  }
  if (mode === "nearest") {
    const response = engine.nearest({ ...params, number: Number(elements["nearest-count"].value) });
    for (const waypoint of response.waypoints ?? []) {
      if (!waypoint?.location) {
        resultText(waypoint?.message || "未找到可吸附道路。", true);
        continue;
      }
      snappedPoints.push(waypoint.location);
      resultLines.push([points[0], waypoint.location]);
      resultText(`${waypoint.name || "未命名道路"} · ${formatDistance(waypoint.distance)}`);
    }
    return;
  }
  const geometryParams = {
    ...params,
    geometries: "geojson",
    overview: "full",
    steps: mode === "route" && elements.steps.checked,
  };
  if (mode === "route") {
    showRoutes(engine.route(geometryParams).routes, {
      title: "路线总览",
      steps: elements.steps.checked,
    });
  } else if (mode === "match") {
    const response = engine.match({ ...geometryParams, tidy: true });
    const tracepoints = response.tracepoints ?? [];
    snappedPoints = tracepoints.filter(point => point?.location).map(point => point.location);
    showRoutes(response.matchings, { title: "匹配路线" });
    showTracepoints(tracepoints);
  } else {
    const response = engine.trip({
      ...geometryParams,
      roundtrip: elements.roundtrip.checked,
      source: "first",
      destination: elements.roundtrip.checked ? "any" : "last",
    });
    showRoutes(response.trips, { title: "行程路线" });
    if (response.waypoints) {
      const order = response.waypoints.map(({ waypoint_index }, index) => [waypoint_index, index + 1]);
      order.sort((a, b) => a[0] - b[0]);
      resultText(`优化访问顺序 · ${order.map(([, index]) => `P${index}`).join(" → ")}`);
    }
  }
}

function runQuery() {
  const [minimum] = modes[currentMode];
  if (points.length < minimum || !dataset?.ready) return;
  const start = performance.now();
  try {
    query(currentMode);
  } catch (error) {
    resultText(describeError(error), true);
  } finally {
    elements.elapsed.textContent = `查询耗时 ${ (performance.now() - start).toFixed(1) } ms`;
  }
  scheduleDraw();
}

function updateQuery() {
  const [minimum, instruction] = modes[currentMode];
  elements.instruction.textContent = instruction;
  elements["roundtrip-option"].hidden = currentMode !== "trip";
  elements["steps-option"].hidden = currentMode !== "route";
  elements["nearest-count-option"].hidden = currentMode !== "nearest";
  elements.undo.disabled = points.length === 0;
  elements.clear.disabled = points.length === 0;
  showPoints(currentMode);
  resultLines = currentMode === "match" && points.length > 1 ? [points] : [];
  snappedPoints = [];
  elements.result.replaceChildren();
  elements.elapsed.textContent = "";
  clearTimeout(queryTimer);
  if (points.length >= minimum) {
    if (!dataset?.ready) {
      resultText("查询引擎未打开。请查看数据载入状态。");
    } else {
      queryTimer = setTimeout(runQuery, 60);
    }
  }
  scheduleDraw();
}

for (const button of elements["mode-switcher"].querySelectorAll("button")) {
  button.addEventListener("click", () => {
    currentMode = button.dataset.mode;
    for (const candidate of elements["mode-switcher"].querySelectorAll("button")) {
      candidate.setAttribute("aria-pressed", String(candidate === button));
    }
    points = [];
    updateQuery();
  });
}
elements.roundtrip.onchange = updateQuery;
elements.steps.onchange = updateQuery;
elements["nearest-count"].onchange = updateQuery;
elements.undo.onclick = () => { points.pop(); updateQuery(); };
elements.clear.onclick = () => { points = []; updateQuery(); };
updateQuery();
