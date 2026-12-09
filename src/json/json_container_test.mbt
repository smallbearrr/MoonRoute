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
test {
  let text = JsonString::{ value: "before", }
  text.value = "after"
  let number = Number::{ value: 1.5, }
  number.value = 2.5
  let object = Object::{ values: { "key": Value::String(text) }, }
  object.values["number"] = Value::Number(number)
  let array = JsonArray::{ values: [Value::Object(object)], }
  array.values.push(Value::Array(array))
  let truth = True::{ }
  let falsity = False::{ }
  let null_value = Null::{ }
  let values = [
    Value::String(text),
    Value::Number(number),
    Value::Object(object),
    Value::Array(array),
    Value::True(truth),
    Value::False(falsity),
    Value::Null(null_value),
  ]
  assert_eq(values.length(), 7)
  assert_eq(text.value, "after")
  assert_eq(number.value, 2.5)
  assert_eq(object.values.length(), 2)
  assert_eq(array.values.length(), 2)
}

///|
test {
  let nested = JsonArray::{ values: [Value::Number(Number::{ value: 1.0, })], }
  let original = Value::Object(Object::{
    values: { "items": Value::Array(nested) },
  })
  let copied = original.deep_copy()
  nested.values.push(Value::Number(Number::{ value: 2.0, }))

  match copied {
    Value::Object(object) =>
      match object.values["items"] {
        Value::Array(array) => {
          assert_eq(array.values.length(), 1)
          match array.values[0] {
            Value::Number(number) => assert_eq(number.value, 1.0)
            _ => assert_true(false)
          }
        }
        _ => assert_true(false)
      }
    _ => assert_true(false)
  }
}
