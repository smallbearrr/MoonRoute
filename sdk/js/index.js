// MoonRoute infrastructure, no OSRM source.

const chunkSize = 64 * 1024;
const conversionBlockSize = 8 * 1024;
const stringOptions = { builtins: ["js-string"], importedStringConstants: "_" };

export class MoonRouteError extends Error {
  constructor(code, message, options) {
    super(message, options);
    this.name = "MoonRouteError";
    this.code = code;
  }
}

async function readModule(source) {
  if (source instanceof ArrayBuffer) return source;
  const response = source instanceof Response ? source : await fetch(source);
  if (!response.ok) {
    throw new MoonRouteError("WasmLoadError", `Could not read the module (HTTP ${response.status}).`);
  }
  return response.arrayBuffer();
}

function runtimeImports(module) {
  const functions = {
    __proto__: null,
    console: { log: (...values) => globalThis.console.log(...values) },
    spectest: { print_char: () => {}, print_i32: () => {} },
    __moonbit_time_unstable: {
      instant_now: () => performance.now(),
      instant_elapsed_as_secs_f64: start => (performance.now() - start) / 1000,
      now: () => BigInt(Date.now()),
    },
  };
  const imports = { __proto__: null, _: Object.create(null) };
  const missing = [];
  // Engines that expose string constants as ordinary imports can receive the
  // same values explicitly. With compile options they are resolved internally.
  for (const { module: namespace, name, kind } of WebAssembly.Module.imports(module)) {
    const namespaceFunctions = functions[namespace];
    if (namespace === "_" && kind === "global") {
      imports._[name] = name;
    } else if (
      kind === "function" &&
      namespaceFunctions &&
      Object.hasOwn(namespaceFunctions, name)
    ) {
      imports[namespace] ??= Object.create(null);
      imports[namespace][name] = namespaceFunctions[name];
    } else {
      missing.push(`${namespace}.${name}`);
    }
  }
  if (missing.length > 0) {
    throw new MoonRouteError(
      "WasmLoadError",
      `Unsupported WebAssembly imports: ${missing.join(", ")}`,
    );
  }
  return imports;
}

export class MoonRoute {
  #api;

  constructor(api) {
    this.#api = api;
  }

  static async create(wasm) {
    try {
      const module = await WebAssembly.compile(await readModule(wasm), stringOptions);
      const instance = await WebAssembly.instantiate(module, runtimeImports(module));
      const engine = new MoonRoute(instance.exports);
      if (typeof engine.version() !== "string") {
        throw new TypeError("The module did not return a JavaScript string.");
      }
      return engine;
    } catch (cause) {
      if (cause instanceof MoonRouteError) throw cause;
      throw new MoonRouteError("WasmLoadError", `Could not initialize the WebAssembly module: ${cause.message}`, { cause });
    }
  }

  #call(name, ...args) {
    try {
      return this.#api[name](...args);
    } catch (cause) {
      throw new MoonRouteError("WasmError", cause.message, { cause });
    }
  }

  #status(name, code, ...args) {
    const response = JSON.parse(this.#call(name, ...args));
    if (!response.ok) throw new MoonRouteError(code, response.error);
    return response;
  }

  #request(name, params) {
    let input;
    try {
      input = JSON.stringify(params);
    } catch (cause) {
      throw new MoonRouteError("InvalidQuery", cause.message, { cause });
    }
    if (input === undefined) {
      throw new MoonRouteError("InvalidQuery", "Expected a JSON value.");
    }
    const result = JSON.parse(this.#call(name, input));
    if (result.code !== "Ok") throw new MoonRouteError(result.code, result.message);
    return result;
  }

  async loadFile(name, buffer) {
    if (typeof name !== "string" || !(buffer instanceof ArrayBuffer) || buffer.byteLength > 0x7FFFFFFF) {
      throw new MoonRouteError("FileError", "Expected a file name and an ArrayBuffer up to 2 GiB minus one byte.");
    }
    const bytes = new Uint8Array(buffer);
    this.#status("file_begin", "FileError", name, bytes.length);
    try {
      for (let offset = 0; offset < bytes.length; offset += chunkSize) {
        const fragments = [];
        const end = Math.min(offset + chunkSize, bytes.length);
        for (let start = offset; start < end; start += conversionBlockSize) {
          fragments.push(String.fromCharCode(...bytes.subarray(start, Math.min(start + conversionBlockSize, end))));
        }
        this.#status("file_append", "FileError", name, fragments.join(""));
      }
      this.#status("file_end", "FileError", name);
    } catch (error) {
      this.#api.file_abort(name);
      throw error;
    }
  }

  async loadFiles(files) {
    for (const [name, buffer] of Object.entries(files)) await this.loadFile(name, buffer);
  }

  listFiles() { return JSON.parse(this.#call("file_list")); }
  clearFiles() { this.#status("file_clear", "FileError"); }

  open(config) {
    let input;
    try {
      input = JSON.stringify(config);
    } catch (cause) {
      throw new MoonRouteError("OpenError", cause.message, { cause });
    }
    return this.#status("open", "OpenError", input ?? "null");
  }

  close() { this.#status("close", "CloseError"); }
  version() { return this.#call("version"); }
  route(params) { return this.#request("route", params); }
  table(params) { return this.#request("table", params); }
  nearest(params) { return this.#request("nearest", params); }
  match(params) { return this.#request("match", params); }
  trip(params) { return this.#request("trip", params); }
  network(bbox) { return this.#request("network", bbox); }
}
