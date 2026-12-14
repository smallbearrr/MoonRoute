// MoonRoute infrastructure, no OSRM source.
import assert from "node:assert/strict";
import { readFile, readdir } from "node:fs/promises";
import path from "node:path";
import { MoonRoute } from "../sdk/js/index.js";

const [wasmPath, dataDirectory] = process.argv.slice(2);
assert.ok(wasmPath, "Expected the compiled module path.");
assert.ok(dataDirectory, "Expected the prepared data directory.");

const wasm = await readFile(wasmPath);
const engine = await MoonRoute.create(wasm.buffer.slice(
  wasm.byteOffset,
  wasm.byteOffset + wasm.byteLength,
));
const version = engine.version();
assert.equal(typeof version, "string");
console.log(`SDK version: ${version}`);

const prefix = "map.osrm";
const filenames = (await readdir(dataDirectory))
  .filter(filename => filename === prefix || filename.startsWith(`${prefix}.`))
  .sort();
assert.ok(filenames.includes(`${prefix}.hsgr`), "Expected a CH graph file.");
for (const filename of filenames) {
  const bytes = await readFile(path.join(dataDirectory, filename));
  await engine.loadFile(filename, bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength));
}

engine.open({ algorithm: "ch", path: prefix });
// Two points along Boulevard des Moulins in the Monaco fixture.
const result = engine.route({
  coordinates: [[7.428596, 43.743666], [7.428936, 43.744371]],
});
assert.equal(result.code, "Ok");
assert.ok(Array.isArray(result.routes) && result.routes.length > 0, "Expected at least one route.");
assert.ok(result.routes[0].distance > 0, "Expected a route between distinct points.");
console.log(`Route: ${result.code}, ${result.routes.length} found, ${result.routes[0].distance} m`);
