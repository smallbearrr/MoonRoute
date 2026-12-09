// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/osrm/json_container.hpp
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
pub(all) struct JsonString {
  mut value : String
}

///|
pub(all) struct Number {
  mut value : Double
}

///|
pub(all) struct Object {
  mut values : Map[String, Value]
}

///|
pub(all) struct JsonArray {
  mut values : @builtin.Array[Value]
}

///|
pub(all) struct True {}

///|
pub(all) struct False {}

///|
pub(all) struct Null {}

///|
pub(all) enum Value {
  String(JsonString)
  Number(Number)
  Object(Object)
  Array(JsonArray)
  True(True)
  False(False)
  Null(Null)
}

///|
pub fn Value::deep_copy(self : Value) -> Value {
  match self {
    String(value) => String(JsonString::{ value: value.value, })
    Number(value) => Number(Number::{ value: value.value, })
    Object(value) => {
      let values : Map[String, Value] = Map([])
      for key, item in value.values {
        values[key] = item.deep_copy()
      }
      Object(Object::{ values, })
    }
    Array(value) => {
      let values : @builtin.Array[Value] = []
      for item in value.values {
        values.push(item.deep_copy())
      }
      Array(JsonArray::{ values, })
    }
    True(_) => True(True::{ })
    False(_) => False(False::{ })
    Null(_) => Null(Null::{ })
  }
}
