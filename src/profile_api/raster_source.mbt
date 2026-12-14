// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/raster_source.hpp, src/extractor/raster_source.cpp

///|
pub(all) struct RasterDatum {
  datum : Int32
}

///|
pub fn RasterDatum::get_invalid() -> Int32 {
  2147483647
}

///|
pub fn RasterDatum::default() -> RasterDatum {
  { datum: RasterDatum::get_invalid(), }
}

///|
pub fn RasterDatum::new(datum : Int32) -> RasterDatum {
  { datum, }
}

///|
pub struct RasterGrid {
  data : Array[Int32]
  xdim : Int32
  ydim : Int32
}

///|
pub fn RasterGrid::new(
  path : String,
  xdim : Int32,
  ydim : Int32,
) -> RasterGrid raise {
  let reader = @io.FileReader::new(path, @io.HasNoFingerprint)
  let values : Array[Int32] = []
  for _ in 0..<ydim {
    let line = reader.read_line(xdim * 11)
    let mut current = 0
    let mut sign = 1
    let mut active = false
    let mut index = 0
    while index < line.length() && line[index] != b'\x00' {
      let byte = line[index]
      if byte == b'-' {
        sign = -1
        active = true
      } else if byte >= b'0' && byte <= b'9' {
        current = current * 10 + (byte.to_int() - b'0'.to_int())
        active = true
      } else if active {
        values.push(current * sign)
        current = 0
        sign = 1
        active = false
      }
      index = index + 1
    }
    if active {
      values.push(current * sign)
    }
  }
  reader.close()
  { data: values, xdim, ydim, }
}

///|
pub fn RasterGrid::get(self : RasterGrid, x : Int32, y : Int32) -> Int32 {
  self.data[y * self.xdim + x]
}

///|
pub(all) struct RasterSource {
  raster_data : RasterGrid
  width : Int32
  height : Int32
  xmin : Int32
  xmax : Int32
  ymin : Int32
  ymax : Int32
}

///|
fn calc_size(min : Int32, max : Int32, count : Int32) -> Float {
  Float::from_double(max.to_double() - min.to_double()) /
  (Float::from_double(count.to_double()) - 1.0F)
}

///|
pub fn RasterSource::new(
  raster_data : RasterGrid,
  width : Int32,
  height : Int32,
  xmin : Int32,
  xmax : Int32,
  ymin : Int32,
  ymax : Int32,
) -> RasterSource {
  { raster_data, width, height, xmin, xmax, ymin, ymax, }
}

///|
pub fn RasterSource::get_raster_data(
  self : RasterSource,
  lon : Int32,
  lat : Int32,
) -> RasterDatum {
  if lon < self.xmin || lon > self.xmax || lat < self.ymin || lat > self.ymax {
    return RasterDatum::default()
  }
  let xstep = calc_size(self.xmin, self.xmax, self.width)
  let ystep = calc_size(self.ymin, self.ymax, self.height)
  let x = ((lon - self.xmin).to_double() / xstep.to_double()).round().to_int()
  let y = ((self.ymax - lat).to_double() / ystep.to_double()).round().to_int()
  RasterDatum::new(self.raster_data.get(x, y))
}

///|
pub fn RasterSource::get_raster_interpolate(
  self : RasterSource,
  lon : Int32,
  lat : Int32,
) -> RasterDatum {
  if lon < self.xmin || lon > self.xmax || lat < self.ymin || lat > self.ymax {
    return RasterDatum::default()
  }
  let xstep = calc_size(self.xmin, self.xmax, self.width)
  let ystep = calc_size(self.ymin, self.ymax, self.height)
  let x_position = Float::from_double((lon - self.xmin).to_double()) / xstep
  let y_position = Float::from_double((self.ymax - lat).to_double()) / ystep
  let x_position_double = x_position.to_double()
  let y_position_double = y_position.to_double()
  let top = @math.floor(y_position_double).max(0.0).to_int()
  let bottom = @math.ceil(y_position_double)
    .min((self.height - 1).to_double())
    .to_int()
  let left = @math.floor(x_position_double).max(0.0).to_int()
  let right = @math.ceil(x_position_double)
    .min((self.width - 1).to_double())
    .to_int()
  let from_left = x_position - Float::from_double(left.to_double())
  let from_top = y_position - Float::from_double(top.to_double())
  let from_right = 1.0F - from_left
  let from_bottom = 1.0F - from_top
  let value = Float::from_double(self.raster_data.get(left, top).to_double()) *
    (from_right * from_bottom) +
    Float::from_double(self.raster_data.get(right, top).to_double()) *
    (from_left * from_bottom) +
    Float::from_double(self.raster_data.get(left, bottom).to_double()) *
    (from_right * from_top) +
    Float::from_double(self.raster_data.get(right, bottom).to_double()) *
    (from_left * from_top)
  RasterDatum::new(value.to_double().to_int())
}

///|
pub struct RasterCache {
  loaded_sources : Array[RasterSource]
  loaded_source_paths : Array[(String, Int32)]
}

///|
let raster_cache : Ref[RasterCache] = Ref({
  loaded_sources: [],
  loaded_source_paths: [],
})

///|
pub fn RasterCache::get_instance() -> RasterCache {
  raster_cache.val
}

///|
pub fn RasterCache::get_loaded_sources(
  self : RasterCache,
) -> Array[RasterSource] {
  self.loaded_sources
}

///|
pub fn RasterCache::get_loaded_source_paths(
  self : RasterCache,
) -> Array[(String, Int32)] {
  self.loaded_source_paths
}

///|
pub struct RasterContainer {
  unit : Unit
}

///|
pub fn RasterContainer::new() -> RasterContainer {
  { unit: (), }
}

///|
pub fn RasterContainer::load_raster_source(
  self : RasterContainer,
  path : String,
  xmin : Double,
  xmax : Double,
  ymin : Double,
  ymax : Double,
  nrows : Int32,
  ncols : Int32,
) -> Int32 raise {
  let cache = RasterCache::get_instance()
  for (loaded_path, source_id) in cache.loaded_source_paths {
    if loaded_path == path {
      @base.Log::new(@base.LogInfo)
      .write(
        "[source loader] Already loaded source '\{path}' at source_id \{source_id}",
      )
      .flush()
      @sys.flush_stdout()
      return source_id
    }
  }
  @base.Log::new(@base.LogInfo)
  .write("[source loader] Loading from \{path}  ... ")
  .flush()
  @sys.flush_stdout()
  let start = @bench.monotonic_clock_start()
  let grid = RasterGrid::new(path, ncols, nrows)
  let source = RasterSource::new(
    grid,
    ncols,
    nrows,
    @geo.to_fixed_longitude(@geo.FloatLongitude(xmin)).0,
    @geo.to_fixed_longitude(@geo.FloatLongitude(xmax)).0,
    @geo.to_fixed_latitude(@geo.FloatLatitude(ymin)).0,
    @geo.to_fixed_latitude(@geo.FloatLatitude(ymax)).0,
  )
  let source_id = cache.loaded_sources.length()
  let seconds = @bench.monotonic_clock_end(start) / 1_000_000.0
  cache.loaded_source_paths.push((path, source_id))
  cache.loaded_sources.push(source)
  @base.Log::new(@base.LogInfo)
  .write("[source loader] ok, after \{seconds}s")
  .flush()
  @sys.flush_stdout()
  source_id
}

///|
fn get_source(source_id : UInt32) -> RasterSource raise {
  let sources = RasterCache::get_instance().loaded_sources
  if source_id.to_int() >= sources.length() {
    raise @base.exception(
      "Attempted to access source " +
      source_id.to_string() +
      ", but there are only " +
      sources.length().to_string() +
      " loaded",
    )
  }
  sources[source_id.to_int()]
}

///|
pub fn RasterContainer::get_raster_data_from_source(
  self : RasterContainer,
  source_id : UInt32,
  lon : Double,
  lat : Double,
) -> RasterDatum raise {
  let source = get_source(source_id)
  source.get_raster_data(
    @geo.to_fixed_longitude(@geo.FloatLongitude(lon)).0,
    @geo.to_fixed_latitude(@geo.FloatLatitude(lat)).0,
  )
}

///|
pub fn RasterContainer::get_raster_interpolate_from_source(
  self : RasterContainer,
  source_id : UInt32,
  lon : Double,
  lat : Double,
) -> RasterDatum raise {
  let source = get_source(source_id)
  source.get_raster_interpolate(
    @geo.to_fixed_longitude(@geo.FloatLongitude(lon)).0,
    @geo.to_fixed_latitude(@geo.FloatLatitude(lat)).0,
  )
}
