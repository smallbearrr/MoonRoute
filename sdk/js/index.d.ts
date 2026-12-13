// MoonRoute infrastructure, no OSRM source.

export type Coordinate = [longitude: number, latitude: number];
export type Bounds = [west: number, south: number, east: number, north: number];
export type WasmSource = string | URL | Response | ArrayBuffer;
export type Geometry = string | { type: "LineString"; coordinates: Coordinate[] };
export type Overview = "full" | "simplified" | "false" | "by_legs" | false;
export type Annotation = "duration" | "nodes" | "distance" | "weight" | "datasources" | "speed";

export interface EngineConfig {
  algorithm?: "ch" | "mld" | "CH" | "MLD";
  path: string;
}

export interface BaseParams {
  coordinates: Coordinate[] | `polyline(${string})` | `polyline6(${string})`;
  bearings?: ([bearing: number, range: number] | null)[];
  radiuses?: (number | "unlimited" | null)[];
  hints?: (string | null)[];
  approaches?: ("curb" | "opposite" | "unrestricted" | null)[];
  exclude?: string[];
  generate_hints?: boolean;
  skip_waypoints?: boolean;
  snapping?: "default" | "any";
  format?: "json";
}

export interface RouteParams extends BaseParams {
  alternatives?: boolean | number;
  steps?: boolean;
  annotations?: boolean | Annotation[];
  geometries?: "polyline" | "polyline6" | "geojson";
  overview?: Overview;
  continue_straight?: boolean | "default" | null;
  waypoints?: number[];
}

export interface TableParams extends BaseParams {
  sources?: number[];
  destinations?: number[];
  annotations?: boolean | ("duration" | "distance")[];
  fallback_speed?: number;
  fallback_coordinate?: "input" | "snapped";
  scale_factor?: number;
}

export interface NearestParams extends BaseParams {
  number?: number;
}

export interface MatchParams extends RouteParams {
  timestamps?: number[];
  gaps?: "split" | "ignore";
  tidy?: boolean;
}

export interface TripParams extends RouteParams {
  roundtrip?: boolean;
  source?: "any" | "first";
  destination?: "any" | "last";
}

export interface Waypoint {
  location: Coordinate;
  name: string;
  distance: number;
  hint?: string;
}

export type RouteAnnotation = Partial<Record<Annotation, number[]>> & {
  metadata?: { datasource_names: string[] };
};

export interface RouteLeg {
  distance: number;
  duration: number;
  weight: number;
  summary: string;
  geometry?: Geometry;
  steps: Record<string, unknown>[];
  annotation?: RouteAnnotation;
}

export interface Route {
  distance: number;
  duration: number;
  weight: number;
  weight_name: string;
  geometry?: Geometry;
  legs: RouteLeg[];
}

export interface QueryResponse {
  code: "Ok";
  data_version?: string;
}

export interface RouteResponse extends QueryResponse {
  routes: Route[];
  waypoints?: Waypoint[];
}

export interface TableResponse extends QueryResponse {
  durations?: (number | null)[][];
  distances?: (number | null)[][];
  sources?: Waypoint[];
  destinations?: Waypoint[];
  fallback_speed_cells?: [row: number, column: number][];
}

export interface NearestResponse extends QueryResponse {
  waypoints?: NearestWaypoint[] | (NearestWaypoint[] | {
    code: "NoSegment";
    message: string;
  })[];
}

export interface NearestWaypoint extends Waypoint {
  nodes: [number, number];
}

export interface MatchResponse extends QueryResponse {
  matchings: (Route & { confidence: number })[];
  tracepoints?: ((Waypoint & {
    matchings_index: number;
    waypoint_index: number | null;
    alternatives_count: number;
  }) | null)[];
}

export interface TripResponse extends QueryResponse {
  trips: Route[];
  waypoints?: (Waypoint & { trips_index: number; waypoint_index: number })[];
}

export interface NetworkResponse extends QueryResponse {
  bounds: Bounds | null;
  segments: Coordinate[][];
  truncated: boolean;
}

export class MoonRouteError extends Error {
  constructor(code: string, message: string, options?: ErrorOptions);
  readonly code: string;
}

export class MoonRoute {
  private constructor();
  static create(wasm: WasmSource): Promise<MoonRoute>;
  loadFile(name: string, buffer: ArrayBuffer): Promise<void>;
  loadFiles(files: Record<string, ArrayBuffer>): Promise<void>;
  listFiles(): string[];
  clearFiles(): void;
  open(config: EngineConfig): { ok: true };
  close(): void;
  version(): string;
  route(params: RouteParams): RouteResponse;
  table(params: TableParams): TableResponse;
  nearest(params: NearestParams): NearestResponse;
  match(params: MatchParams): MatchResponse;
  trip(params: TripParams): TripResponse;
  network(request: Bounds | null | { bbox?: Bounds | null; path?: string }): NetworkResponse;
}
