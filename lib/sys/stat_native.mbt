// MoonRoute infrastructure, no OSRM source.

///|
#borrow(path, result)
extern "c" fn stat_path_ffi(path : Bytes, result : FixedArray[Int64]) -> Int32 = "moonroute_stat_path"

///|
#borrow(result)
extern "c" fn fstat_descriptor_ffi(
  descriptor : Int32,
  result : FixedArray[Int64],
) -> Int32 = "moonroute_fstat_descriptor"

///|
fn decode_stat_result(
  status : Int32,
  result : FixedArray[Int64],
) -> (Int64, Bool) raise {
  if status < 0 {
    raise @base.exception("stat failed with errno \{(-status)}")
  }
  (result[0], result[1] != 0L)
}

///|
fn stat_path_impl(path : String) -> (Int64, Bool) raise {
  let encoded = @utf8.encode(path) + Bytes::make(1, 0)
  let result = FixedArray::make(2, 0L)
  decode_stat_result(stat_path_ffi(encoded, result), result)
}

///|
fn fstat_descriptor_impl(descriptor : Int32) -> (Int64, Bool) raise {
  let result = FixedArray::make(2, 0L)
  decode_stat_result(fstat_descriptor_ffi(descriptor, result), result)
}

///|
fn is_regular_file_impl(path : String) -> Bool raise {
  let encoded = @utf8.encode(path) + Bytes::make(1, 0)
  let result = FixedArray::make(2, 0L)
  let status = stat_path_ffi(encoded, result)
  if status < 0 && result[1] == -1L {
    return false
  }
  let (_, regular) = decode_stat_result(status, result)
  regular
}
