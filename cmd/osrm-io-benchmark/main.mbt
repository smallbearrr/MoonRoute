// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/tools/io-benchmark.cpp

///|
const NUMBER_OF_BYTES : Int32 = 1073741824

///|
const BLOCK_SIZE : Int32 = 4096

///|
const NUMBER_OF_BLOCKS : Int32 = 1000

///|
struct Statistics {
  min : Double
  max : Double
  med : Double
  mean : Double
  dev : Double
}

///|
fn log_info(message : String) -> Unit {
  @base.Log::new(@base.LogInfo).write(message).flush()
}

///|
fn log_debug(message : String) -> Unit {
  @base.Log::new(@base.LogDebug).write(message).flush()
}

///|
fn log_warning(message : String) -> Unit {
  @base.Log::new(@base.LogWarning).write(message).flush()
}

///|
fn number_text(value : Double) -> String {
  let scaled = (value * 100000.0).to_int64()
  let integer = scaled / 100000L
  let fraction = (scaled % 100000L).abs().to_string()
  let padded = if fraction.length() >= 5 {
    fraction
  } else if fraction.length() == 4 {
    "0" + fraction
  } else if fraction.length() == 3 {
    "00" + fraction
  } else if fraction.length() == 2 {
    "000" + fraction
  } else if fraction.length() == 1 {
    "0000" + fraction
  } else {
    "00000"
  }
  "\{integer}.\{padded}"
}

///|
fn zeroes(count : Int32) -> String {
  let mut result = ""
  for _ in 0..<count {
    result += "0"
  }
  result
}

///|
fn csv_number_text(value : Double) -> String {
  if value == 0.0 {
    return "0"
  }
  let negative = value < 0.0
  let mut scaled = if negative { -value } else { value }
  let mut exponent = 0
  while scaled >= 10.0 {
    scaled /= 10.0
    exponent += 1
  }
  while scaled < 1.0 {
    scaled *= 10.0
    exponent -= 1
  }
  let mut significant = (scaled * 100000.0 + 0.5).to_int64()
  if significant == 1000000L {
    significant = 100000L
    exponent += 1
  }
  let digits = significant.to_string()
  let mut end = digits.length()
  while end > 1 && digits[end - 1] == '0' {
    end -= 1
  }
  let significant_digits = digits[0:end]
  let sign = if negative { "-" } else { "" }
  if exponent < -4 || exponent >= 6 {
    let fraction = if significant_digits.length() > 1 {
      "." + significant_digits[1:].to_owned()
    } else {
      ""
    }
    let exponent_sign = if exponent < 0 { "-" } else { "+" }
    let exponent_digits = (if exponent < 0 { -exponent } else { exponent }).to_string()
    let padded_exponent = if exponent_digits.length() < 2 {
      "0" + exponent_digits
    } else {
      exponent_digits
    }
    "\{sign}\{significant_digits[0:1]}\{fraction}e\{exponent_sign}\{padded_exponent}"
  } else {
    let point = exponent + 1
    if point >= significant_digits.length() {
      "\{sign}\{significant_digits}\{zeroes(point - significant_digits.length())}"
    } else if point > 0 {
      "\{sign}\{significant_digits[0:point]}.\{significant_digits[point:]}"
    } else {
      "\{sign}0.\{zeroes(-point)}\{significant_digits}"
    }
  }
}

///|
fn run_statistics(values : Array[Double]) -> Statistics {
  values.sort()
  let mut sum = 0.0
  let mut square_sum = 0.0
  for value in values {
    sum += value
    square_sum += value * value
  }
  let mean = sum / values.length().to_double()
  {
    min: values[0],
    max: values[values.length() - 1],
    med: values[values.length() / 2],
    mean,
    dev: (square_sum / values.length().to_double() - mean * mean).sqrt(),
  }
}

///|
fn stats_text(stats : Statistics) -> String {
  "min: \{number_text(stats.min)}ms, mean: \{number_text(stats.mean)}ms, med: \{number_text(stats.med)}ms, max: \{number_text(stats.max)}ms, dev: \{number_text(stats.dev)}ms"
}

///|
fn random_bytes(length : Int32) -> Bytes raise {
  match @env.rand(length) {
    Some(bytes) => bytes
    None => raise @base.exception("random number generation failed")
  }
}

///|
fn random_block() -> Int32 raise {
  let random = random_bytes(4)
  let value = random[0].to_uint() |
    (random[1].to_uint() << 8) |
    (random[2].to_uint() << 16) |
    (random[3].to_uint() << 24)
  (value % 262143U).reinterpret_as_int()
}

///|
fn write_csv(path : String, values : Array[Double]) -> Unit raise {
  let output = StringBuilder()
  for index, value in values {
    output.write_string(index.to_string())
    output.write_string(", ")
    output.write_string(csv_number_text(value))
    output.write_char('\n')
  }
  let contents = @utf8.encode(output.to_string())
  let descriptor = @sys.fileio_open(path, true, true, true, false, false)
  let _ = @sys.fileio_write(descriptor, contents, contents.length().to_int64())
  @sys.fileio_close(descriptor)
}

///|
fn configure_no_cache(descriptor : Int32) -> Unit raise {
  @sys.fileio_set_cache(descriptor, @sys.FILEIO_CACHE_NOCACHE, 1)
  @sys.fileio_set_cache(descriptor, @sys.FILEIO_CACHE_RDAHEAD, 0)
}

///|
fn write_data(path : String) -> Unit raise {
  let data = random_bytes(NUMBER_OF_BYTES)
  // Linux uses O_SYNC. O_DIRECT is omitted because Bytes does not guarantee alignment.
  let platform = @sys.fileio_platform()
  let descriptor = @sys.fileio_open(
    path,
    true,
    true,
    true,
    true,
    platform == @sys.Linux,
  )
  if platform == @sys.MacOS {
    configure_no_cache(descriptor)
  }
  let timer = @platform.Timer::start()
  let written = @sys.fileio_write(descriptor, data, NUMBER_OF_BYTES.to_int64())
  let seconds = timer.stop().sec()
  @sys.fileio_close(descriptor)
  log_debug(
    "writing raw 1GB took \{number_text(seconds)}s, wrote \{written} bytes",
  )
  log_info("raw write performance: \{number_text(1048576.0 / seconds)}MB/sec")
  log_debug("finished creation of random data. Flush disk cache now!")
}

///|
fn read_benchmark(path : String) -> Unit raise {
  let raw = Bytes::make(NUMBER_OF_BYTES, 0)
  let single_block = Bytes::make(BLOCK_SIZE, 0)
  // Linux uses O_SYNC. O_DIRECT is omitted because Bytes does not guarantee alignment.
  let platform = @sys.fileio_platform()
  let descriptor = @sys.fileio_open(
    path,
    false,
    false,
    false,
    false,
    platform == @sys.Linux,
  )
  if platform == @sys.MacOS {
    configure_no_cache(descriptor)
  }

  let timer = @platform.Timer::start()
  let raw_read = @sys.fileio_read(descriptor, raw, NUMBER_OF_BYTES.to_int64())
  let raw_seconds = timer.stop().sec()
  log_debug("read \{raw_read} bytes")
  log_info(
    "raw read performance: \{number_text(1048576.0 / raw_seconds)}MB/sec",
  )

  let random_timings : Array[Double] = []
  log_debug("running 1000 random I/Os of 4KB")
  for _ in 0..<NUMBER_OF_BLOCKS {
    let offset = random_block().to_int64() * BLOCK_SIZE.to_int64()
    let timer = @platform.Timer::start()
    let _ = @sys.fileio_seek(descriptor, offset)
    let count = @sys.fileio_read(
      descriptor,
      single_block,
      BLOCK_SIZE.to_int64(),
    )
    let seconds = timer.stop().sec()
    if count < BLOCK_SIZE.to_int64() {
      log_warning("short random read: \{count} bytes at offset \{offset}")
    }
    random_timings.push(seconds)
  }
  write_csv("random.csv", random_timings)
  let random_stats = run_statistics(random_timings)
  log_info("raw random I/O: \{stats_text(random_stats)}")

  let sequential_timings : Array[Double] = []
  for index in 0..<NUMBER_OF_BLOCKS {
    let offset = index.to_int64() * BLOCK_SIZE.to_int64()
    let timer = @platform.Timer::start()
    let _ = @sys.fileio_seek(descriptor, offset)
    let count = @sys.fileio_read(
      descriptor,
      single_block,
      BLOCK_SIZE.to_int64(),
    )
    let seconds = timer.stop().sec()
    if count < BLOCK_SIZE.to_int64() {
      log_warning("short sequential read: \{count} bytes at offset \{offset}")
    }
    sequential_timings.push(seconds)
  }
  @sys.fileio_close(descriptor)
  write_csv("sequential.csv", sequential_timings)
  let sequential_stats = run_statistics(sequential_timings)
  log_info("raw sequential I/O: \{stats_text(sequential_stats)}")

  @sys.fileio_remove(path)
  log_debug("removing temporary files")
}

///|
fn main raise {
  @base.get_instance().unmute()
  let args = @env.args()
  if args.length() == 1 {
    log_warning("usage: \{args[0]} /path/on/device")
    @env.exit(-1)
  }
  if @sys.fileio_platform() == @sys.FreeBSD {
    log_info("Not supported on FreeBSD")
    return
  }
  if @sys.fileio_platform() == @sys.Windows {
    log_info("Not supported on Windows")
    return
  }
  let path = args[1] + "/osrm.tst"
  log_debug("temporary file: \{path}")
  if args.length() == 2 {
    write_data(path)
  } else {
    read_benchmark(path)
  }
}
