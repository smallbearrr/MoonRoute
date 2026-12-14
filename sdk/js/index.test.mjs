// MoonRoute infrastructure, no OSRM source.
import assert from "node:assert/strict";
import { test } from "node:test";
import { MoonRoute, MoonRouteError } from "./index.js";

const encode = new TextEncoder();

function wasmName(name) {
  const bytes = encode.encode(name);
  return [bytes.length, ...bytes];
}

// The start function calls the first import with 42. The version function
// returns the imported string constant.
function moduleWithImports(functionImports) {
  const imports = [
    functionImports.length + 1,
    ...functionImports.flatMap(([namespace, name]) => [
      ...wasmName(namespace), ...wasmName(name), 0, 0,
    ]),
    ...wasmName("_"), ...wasmName("fixture-version"), 3, 0x6f, 0,
  ];
  return Uint8Array.of(
    0x00, 0x61, 0x73, 0x6d, 1, 0, 0, 0, // Header
    1, 12, 3, 0x60, 1, 0x7f, 0, 0x60, 0, 1, 0x6f, 0x60, 0, 0, // Types
    2, imports.length, ...imports,
    3, 3, 2, 1, 2, // Function declarations
    7, 11, 1, ...wasmName("version"), 0, functionImports.length,
    8, 1, functionImports.length + 1, // Start
    10, 13, 2, 4, 0, 0x23, 0, 0x0b, 6, 0, 0x41, 42, 0x10, 0, 0x0b, // Bodies
  ).buffer;
}

test("forwards the Wasm console.log import and returns the version string", async t => {
  const log = t.mock.method(console, "log", () => {});
  const sdk = await MoonRoute.create(moduleWithImports([["console", "log"]]));
  assert.equal(sdk.version(), "fixture-version");
  assert.deepEqual(log.mock.calls.map(call => call.arguments), [[42]]);
});

test("lists all unknown function imports before instantiating", async () => {
  await assert.rejects(MoonRoute.create(moduleWithImports([
    ["unavailable", "run"],
    ["console", "toString"],
    ["constructor", "call"],
  ])), {
    name: MoonRouteError.name,
    code: "WasmLoadError",
    message: "Unsupported WebAssembly imports: unavailable.run, console.toString, constructor.call",
  });
});
