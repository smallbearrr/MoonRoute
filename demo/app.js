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
let points = [];
let roads = [];
let resultLines = [];
let snappedPoints = [];
let drag;
let previewTimer;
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

function pathLines(lines, color, width) {
  paint.beginPath();
  for (const line of lines) {
    if (line.length < 2) continue;
    paint.moveTo(...project(line[0]));
    for (const point of line.slice(1)) paint.lineTo(...project(point));
  }
  paint.strokeStyle = color;
  paint.lineWidth = width;
  paint.lineCap = "round";
  paint.lineJoin = "round";
  paint.stroke();
}

function draw() {
  frame = undefined;
  paint.setTransform(view.ratio, 0, 0, view.ratio, 0, 0);
  paint.clearRect(0, 0, view.width, view.height);
  pathLines(roads, "#9ba69e", 1);
  pathLines(resultLines, "#fff", 7);
  pathLines(resultLines, "#1c6e60", 4);
  for (const point of snappedPoints) {
    paint.beginPath();
    paint.arc(...project(point), 4, 0, Math.PI * 2);
    paint.fillStyle = "#a56820";
    paint.fill();
  }
  for (const [index, point] of points.entries()) {
    const [x, y] = project(point);
    paint.beginPath();
    paint.arc(x, y, 9, 0, Math.PI * 2);
    paint.fillStyle = "#153630";
    paint.fill();
    paint.strokeStyle = "#fff";
    paint.lineWidth = 2;
    paint.stroke();
    paint.font = "11px system-ui, sans-serif";
    paint.textAlign = "center";
    paint.textBaseline = "middle";
    paint.fillStyle = "#fff";
    paint.fillText(String(index + 1), x, y);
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

function viewChanged() {
  scheduleDraw();
  clearTimeout(previewTimer);
  if (!dataset?.bounds) return;
  previewTimer = setTimeout(() => {
    const [west, north] = unproject(0, 0);
    const [east, south] = unproject(view.width, view.height);
    const bbox = [
      Math.max(-180, west), Math.max(-90, south),
      Math.min(180, east), Math.min(90, north),
    ];
    try {
      const preview = engine.network(dataset.ready ? bbox : { path: dataset.path, bbox });
      roads = preview.segments;
      elements["map-status"].textContent = preview.truncated
        ? `显示 ${roads.length.toLocaleString()} 条路段。放大可查看局部路网。`
        : `当前范围 · ${roads.length.toLocaleString()} 条路段`;
    } catch (error) {
      roads = [];
      elements["map-status"].textContent = describeError(error);
    }
    scheduleDraw();
  }, 80);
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
  viewChanged();
}

new ResizeObserver(() => {
  const firstSize = view.width === 0 || view.height === 0;
  view.width = canvas.clientWidth;
  view.height = canvas.clientHeight;
  view.ratio = window.devicePixelRatio || 1;
  canvas.width = Math.round(view.width * view.ratio);
  canvas.height = Math.round(view.height * view.ratio);
  if (firstSize && dataset?.bounds) fitMap();
  else viewChanged();
}).observe(canvas);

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
  let selected;
  try {
    selected = datasetFiles(files);
  } catch (error) {
    message(elements["load-status"], describeError(error), true);
    return;
  }
  loading = true;
  elements.files.disabled = true;
  message(elements["load-status"], "正在载入模块…");
  try {
    engine ??= await MoonRoute.create(new URL("./moonroute.wasm", import.meta.url));
    engine.close();
    engine.clearFiles();
    dataset = undefined;
    roads = [];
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
    elements["map-empty"].hidden = Boolean(preview.bounds);
    if (preview.bounds) fitMap();
    elements.dataset.textContent = selected.algorithm
      ? `${selected.path} · ${selected.algorithm.toUpperCase()}`
      : selected.path;
    if (!selected.algorithm) throw new Error("未找到完整的 CH 或 MLD 路由文件。");
    engine.open({ algorithm: selected.algorithm, path: selected.path });
    dataset.ready = true;
    message(elements["load-status"], `已载入 ${loaded} 个文件`);
  } catch (error) {
    if (!dataset) elements.dataset.textContent = "数据载入失败";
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
  if (loading || !dataset?.bounds) return;
  const point = unproject(x, y);
  if (Math.abs(point[0]) > 180 || Math.abs(point[1]) > 90) return;
  const mode = elements.mode.value;
  if (mode === "nearest") points = [point];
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
  drag = undefined;
  canvas.classList.remove("dragging");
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
    const label = mode === "route"
      ? index === 0 ? "起点" : index === points.length - 1 ? "终点" : "途经点"
      : "";
    const text = `${label} ${coordinate.map(value => value.toFixed(5)).join(", ")}`.trim();
    const remove = document.createElement("button");
    remove.type = "button";
    remove.textContent = "×";
    remove.setAttribute("aria-label", `删除第 ${index + 1} 个点位`);
    remove.onclick = () => { points.splice(index, 1); updateQuery(); };
    item.append(text, " ", remove);
    elements.points.append(item);
  }
}

function resultText(text, error = false) {
  const paragraph = document.createElement("p");
  message(paragraph, text, error);
  elements.result.append(paragraph);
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
  values[0]?.forEach((_, column) => addHeading(header, column + 1, "col"));
  const body = table.createTBody();
  values.forEach((values, index) => {
    const row = body.insertRow();
    addHeading(row, index + 1, "row");
    for (const value of values) {
      row.insertCell().textContent = value === null ? "—" : value.toFixed(decimals);
    }
  });
  elements.result.append(table);
}

function showRoutes(routes) {
  for (const route of routes) {
    if (route.geometry?.coordinates) resultLines.push(route.geometry.coordinates);
    const minutes = (route.duration / 60).toFixed(1);
    resultText(`${(route.distance / 1000).toFixed(2)} 公里 · ${minutes} 分钟`);
  }
}

function query(mode) {
  const params = { coordinates: points, generate_hints: false };
  if (mode === "table") {
    const response = engine.table({ ...params, annotations: ["duration", "distance"] });
    matrix("时间（秒）", response.durations, 1);
    matrix("距离（米）", response.distances, 0);
    return;
  }
  if (mode === "nearest") {
    const response = engine.nearest(params);
    for (const waypoint of response.waypoints ?? []) {
      snappedPoints.push(waypoint.location);
      resultLines.push([points[0], waypoint.location]);
      resultText(`${waypoint.name || "未命名道路"} · ${waypoint.distance.toFixed(1)} 米`);
    }
    return;
  }
  const geometryParams = { ...params, geometries: "geojson", overview: "full" };
  if (mode === "route") showRoutes(engine.route(geometryParams).routes);
  else if (mode === "match") {
    const response = engine.match({ ...geometryParams, tidy: true });
    snappedPoints = response.tracepoints?.filter(Boolean).map(point => point.location) ?? [];
    showRoutes(response.matchings);
    resultText(`匹配点 ${snappedPoints.length} / ${points.length}`);
  } else {
    const response = engine.trip({
      ...geometryParams,
      roundtrip: elements.roundtrip.checked,
      source: "first",
      destination: elements.roundtrip.checked ? "any" : "last",
    });
    showRoutes(response.trips);
    if (response.waypoints) {
      const order = response.waypoints.map(({ waypoint_index }, index) => [waypoint_index, index + 1]);
      order.sort((a, b) => a[0] - b[0]);
      resultText(order.map(([, index]) => index).join(" → "));
    }
  }
}

function updateQuery() {
  const mode = elements.mode.value;
  const [minimum, instruction] = modes[mode];
  elements.instruction.textContent = instruction;
  elements["roundtrip-option"].hidden = mode !== "trip";
  elements.undo.disabled = points.length === 0;
  elements.clear.disabled = points.length === 0;
  showPoints(mode);
  resultLines = mode === "match" && points.length > 1 ? [points] : [];
  snappedPoints = [];
  elements.result.replaceChildren();
  elements.elapsed.textContent = "";
  if (points.length >= minimum) {
    if (!dataset?.ready) {
      resultText("查询引擎未打开。请查看数据载入状态。");
    } else {
      const start = performance.now();
      try {
        query(mode);
      } catch (error) {
        resultText(describeError(error), true);
      } finally {
        elements.elapsed.textContent = `${(performance.now() - start).toFixed(1)} 毫秒`;
      }
    }
  }
  scheduleDraw();
}

elements.mode.onchange = () => { points = []; updateQuery(); };
elements.roundtrip.onchange = updateQuery;
elements.undo.onclick = () => { points.pop(); updateQuery(); };
elements.clear.onclick = () => { points = []; updateQuery(); };
updateQuery();
