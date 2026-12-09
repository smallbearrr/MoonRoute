// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/parsing_toolkit.hpp

///|
pub fn trimLaneString(
  lane_string : String,
  count_left : Int32,
  count_right : Int32,
) -> String {
  let mut result = lane_string
  if count_left != 0 {
    let mut sane = count_left < result.length().to_int()
    for index = 0; index < count_left; index = index + 1 {
      if result.get_char(index) != Some('|') {
        sane = false
        break
      }
    }
    if sane {
      result = result[count_left.to_int():].to_owned()
    }
  }
  if count_right != 0 {
    let mut sane = count_right < result.length().to_int()
    for offset = 0; offset < count_right; offset = offset + 1 {
      let index = result.length().to_int() - offset - 1
      if result.get_char(index) != Some('|') {
        sane = false
        break
      }
    }
    if sane {
      result = result[:result.length().to_int() - count_right].to_owned()
    }
  }
  result
}

///|
fn split_keep_empty(value : String) -> Array[String] {
  let parts : Array[String] = []
  let mut start = 0
  for index = 0; index < value.length().to_int(); index = index + 1 {
    if value.get_char(index) == Some('|') {
      parts.push(value[start:index].to_owned())
      start = index + 1
    }
  }
  parts.push(value[start:].to_owned())
  parts
}

///|
pub fn applyAccessTokens(
  lane_string : String,
  access_tokens : String,
) -> String {
  let lanes = split_keep_empty(lane_string)
  let access = split_keep_empty(access_tokens)
  if lanes.length() != access.length() {
    return lane_string
  }
  let result = StringBuilder()
  let mut has_content = false
  for index, token in lanes {
    if access[index] == "yes" {
      if has_content {
        result.write_string("|")
      }
      result.write_string(token)
      if token != "" {
        has_content = true
      }
    }
  }
  result.to_string()
}
