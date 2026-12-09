// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/json_deep_compare.hpp
// Copyright (c) 2017, Project OSRM contributors
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without modification,
// are permitted provided that the following conditions are met:
//
// Redistributions of source code must retain the above copyright notice, this list
// of conditions and the following disclaimer.
// Redistributions in binary form must reproduce the above copyright notice, this
// list of conditions and the following disclaimer in the documentation and/or
// other materials provided with the distribution.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
// ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
// WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR
// ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
// (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
// LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
// ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
// (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
// SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

///|
pub struct Comparator {
  reason : Ref[String]
  lhs_path : String
  rhs_path : String
}

///|
pub fn Comparator::new(
  reason : Ref[String],
  lhs_path : String,
  rhs_path : String,
) -> Comparator {
  { reason, lhs_path, rhs_path, }
}

///|
pub fn Comparator::compare(self : Comparator, lhs : Value, rhs : Value) -> Bool {
  compare_at(lhs, rhs, self.reason, self.lhs_path, self.rhs_path)
}

///|
pub fn compare(reference : Value, result : Value, reason : Ref[String]) -> Bool {
  compare_at(reference, result, reason, "reference", "result")
}

///|
fn compare_at(
  lhs : Value,
  rhs : Value,
  reason : Ref[String],
  lhs_path : String,
  rhs_path : String,
) -> Bool {
  match (lhs, rhs) {
    (Value::String(left), Value::String(right)) => {
      let is_same = left.value == right.value
      if !is_same {
        reason.val = "\{lhs_path} (= \"\{left.value}\") != \{rhs_path} (= \"\{right.value}\")"
      }
      is_same
    }
    (Value::Number(left), Value::Number(right)) => {
      let is_same = left.value == right.value
      if !is_same {
        reason.val = "\{lhs_path} (= \{format_fixed_six(left.value)}) != \{rhs_path} (= \{format_fixed_six(right.value)})"
      }
      is_same
    }
    (Value::Object(left), Value::Object(right)) => {
      let left_keys = sorted_keys(left.values)
      let right_keys = sorted_keys(right.values)
      for key in left_keys {
        if !right.values.contains(key) {
          reason.val = "\{rhs_path} doesn't have key \"\{key}\""
          return false
        }
      }
      for key in right_keys {
        if !left.values.contains(key) {
          reason.val = "\{lhs_path} doesn't have key \"\{key}\""
          return false
        }
      }
      for key in left_keys {
        if !compare_at(
            left.values[key],
            right.values[key],
            reason,
            "\{lhs_path}.\{key}",
            "\{rhs_path}.\{key}",
          ) {
          return false
        }
      }
      true
    }
    (Value::Array(left), Value::Array(right)) => {
      if left.values.length() != right.values.length() {
        reason.val = "\{lhs_path}.length \{left.values.length()} != \{rhs_path}.length \{right.values.length()}"
        return false
      }
      for index, left_value in left.values {
        if !compare_at(
            left_value,
            right.values[index],
            reason,
            "\{lhs_path}[\{index}]",
            "\{rhs_path}[\{index}]",
          ) {
          return false
        }
      }
      true
    }
    (Value::True(_), Value::True(_)) => true
    (Value::False(_), Value::False(_)) => true
    (Value::Null(_), Value::Null(_)) => true
    (Value::False(_), Value::True(_)) => {
      reason.val = "\{lhs_path} is false but \{rhs_path} is true"
      false
    }
    (Value::True(_), Value::False(_)) => {
      reason.val = "\{lhs_path} is true but \{rhs_path} is false"
      false
    }
    _ => {
      reason.val = "\{lhs_path} and \{rhs_path} have different types"
      false
    }
  }
}

///|
fn format_fixed_six(value : Double) -> String {
  if value > -9_000_000_000_000.0 && value < 9_000_000_000_000.0 {
    let negative = value < 0.0
    let scaled = @math.floor(value.abs() * 1_000_000.0 + 0.5).to_int64()
    let whole = scaled / 1_000_000L
    let fraction = (scaled % 1_000_000L).to_int()
    let fraction_text = fraction.to_string()
    let padded_fraction = if fraction < 10 {
      "00000\{fraction_text}"
    } else if fraction < 100 {
      "0000\{fraction_text}"
    } else if fraction < 1_000 {
      "000\{fraction_text}"
    } else if fraction < 10_000 {
      "00\{fraction_text}"
    } else if fraction < 100_000 {
      "0\{fraction_text}"
    } else {
      fraction_text
    }
    let sign = if negative { "-" } else { "" }
    "\{sign}\{whole.to_string()}.\{padded_fraction}"
  } else {
    value.to_string()
  }
}

///|
fn sorted_keys(values : Map[String, Value]) -> Array[String] {
  let keys : Array[String] = []
  for key, _ in values {
    keys.push(key)
  }
  keys.sort()
  keys
}
