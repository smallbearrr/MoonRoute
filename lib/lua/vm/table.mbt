// Ported from Lua 5.4.7 (MIT): lua/src/ltable.c
//
// Copyright (C) 1994-2024 Lua.org, PUC-Rio.
//
// Permission is hereby granted, free of charge, to any person obtaining
// a copy of this software and associated documentation files (the
// "Software"), to deal in the Software without restriction, including
// without limitation the rights to use, copy, modify, merge, publish,
// distribute, sublicense, and/or sell copies of the Software, and to
// permit persons to whom the Software is furnished to do so, subject to
// the following conditions:
//
// The above copyright notice and this permission notice shall be
// included in all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
// MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
// IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY
// CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
// TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
// SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

///|
pub struct Table {
  id : UInt64
  sequence : Array[Value]
  mut boundary : Int64
  positions : Map[TableKey, Int32]
  entries : Array[(Value, Value)]
  mut metatable : Table?
  priv mut frozen_name : String?
}

///|
#derive(Eq, Hash)
pub enum TableKey {
  BoolKey(Bool)
  IntKey(Int64)
  FloatKey(UInt64)
  StringKey(Bytes)
  ObjectKey(UInt64)
}

///|
fn table_key(value : Value) -> TableKey? {
  match value {
    Nil => None
    Boolean(flag) => Some(BoolKey(flag))
    Integer(integer) => Some(IntKey(integer))
    Float(number) =>
      if number.is_nan() {
        None
      } else {
        Some(FloatKey(number.reinterpret_as_uint64()))
      }
    String(bytes) => Some(StringKey(bytes))
    _ => value.identity().map(fn(id) { ObjectKey(id) })
  }
}

///|
pub fn Table::new() -> Table {
  Table::with_array_size(0)
}

///|
fn Table::with_array_size(size : Int32) -> Table {
  {
    id: new_identity(),
    sequence: Array::make(size, Nil),
    boundary: 0L,
    positions: {},
    entries: [],
    metatable: None,
    frozen_name: None,
  }
}

///|
fn normalize_key(key : Value) -> Value {
  match key {
    Float(number) =>
      match exact_integer(number) {
        Some(integer) => Integer(integer)
        None => key
      }
    _ => key
  }
}

///|
pub fn Table::get(self : Table, key : Value) -> Value {
  let key = normalize_key(key)
  if key is Integer(index) &&
    index > 0L &&
    index <= self.sequence.length().to_int64() {
    return self.sequence[index.to_int() - 1]
  }
  match table_key(key) {
    Some(hash) =>
      match self.positions.get(hash) {
        Some(index) => self.entries[index].1
        None => Nil
      }
    None => Nil
  }
}

///|
fn Table::set_hash(
  self : Table,
  hash : TableKey,
  key : Value,
  value : Value,
) -> Unit {
  match self.positions.get(hash) {
    Some(index) => self.entries[index] = (key, value)
    None =>
      if !(value is Nil) {
        self.positions.set(hash, self.entries.length())
        self.entries.push((key, value))
      }
  }
}

///|
pub fn Table::set(
  self : Table,
  key : Value,
  value : Value,
) -> Unit raise LuaError {
  if self.frozen_name is Some(name) {
    raise LuaError(Value::str("\{name} is read-only"), "")
  }
  let key = normalize_key(key)
  guard table_key(key) is Some(hash) else {
    let message = if key is Nil {
      "table index is nil"
    } else {
      "table index is NaN"
    }
    raise LuaError(Value::str(message), "")
  }
  if key is Integer(index) &&
    index > 0L &&
    index <= self.sequence.length().to_int64() + 1L {
    let at = index.to_int() - 1
    if self.positions.get(hash) is Some(old) {
      self.entries[old] = (key, Nil)
      if !(value is Nil) {
        self.positions.remove(hash)
      }
    }
    if at < self.sequence.length() {
      self.sequence[at] = value
    } else if !(value is Nil) {
      self.sequence.push(value)
      while self.positions.get(IntKey(self.sequence.length().to_int64() + 1L))
            is Some(next) {
        let (key, value) = self.entries[next]
        if value is Nil {
          break
        }
        self.entries[next] = (key, Nil)
        self.positions.remove(IntKey(self.sequence.length().to_int64() + 1L))
        self.sequence.push(value)
      }
    }
    if value is Nil && index == self.boundary {
      while self.boundary > 0L &&
            self.sequence[self.boundary.to_int() - 1] is Nil {
        self.boundary -= 1L
      }
    } else if !(value is Nil) && index > self.boundary {
      self.boundary = self.sequence.length().to_int64().max(index)
      while self.sequence[self.boundary.to_int() - 1] is Nil {
        self.boundary -= 1L
      }
    }
    return
  }
  self.set_hash(hash, key, value)
}

///|
pub fn Table::get_str(self : Table, key : String) -> Value {
  self.get_bytes(@utf8.encode(key))
}

///|
fn Table::get_bytes(self : Table, key : Bytes) -> Value {
  match self.positions.get(StringKey(key)) {
    Some(index) => self.entries[index].1
    None => Nil
  }
}

///|
pub fn Table::set_str(self : Table, key : String, value : Value) -> Unit {
  if self.frozen_name is Some(_) {
    return
  }
  self.set_bytes(@utf8.encode(key), value)
}

///|
fn Table::set_bytes(self : Table, key : Bytes, value : Value) -> Unit {
  self.set_hash(StringKey(key), String(key), value)
}

///|
pub fn Table::len(self : Table) -> Int64 {
  self.boundary
}

///|
pub fn Table::next(self : Table, key : Value) -> (Value, Value)? raise LuaError {
  let normalized = normalize_key(key)
  let mut array_start = 0
  let mut hash_start = 0
  match normalized {
    Nil => ()
    Integer(index) if index > 0L && index <= self.sequence.length().to_int64() =>
      array_start = index.to_int()
    _ => {
      array_start = self.sequence.length()
      match table_key(normalized).bind(fn(hash) { self.positions.get(hash) }) {
        Some(position) => hash_start = position + 1
        None => raise LuaError(Value::str("invalid key to 'next'"), "")
      }
    }
  }
  for at = array_start; at < self.sequence.length(); at = at + 1 {
    let value = self.sequence[at]
    if !(value is Nil) {
      return Some((Integer(at.to_int64() + 1L), value))
    }
  }
  for at = hash_start; at < self.entries.length(); at = at + 1 {
    let entry = self.entries[at]
    if !(entry.1 is Nil) {
      return Some(entry)
    }
  }
  None
}

///|
pub fn Table::get_metatable(self : Table) -> Table? {
  self.metatable
}

///|
pub fn Table::set_metatable(self : Table, metatable : Table?) -> Unit {
  if self.frozen_name is None {
    self.metatable = metatable
  }
}

///|
/// Seal a host table after initialization. Script writes through both ordinary
/// assignment and rawset raise an error. Host setters with no error result
/// leave a frozen table intact.
pub fn Table::freeze(self : Table, name : String) -> Unit {
  if self.frozen_name is Some(_) {
    return
  }
  let meta = Table::new()
  meta.set_str("__metatable", Boolean(false))
  self.metatable = Some(meta)
  self.frozen_name = Some(name)
}

///|
pub fn Table::entries_in_order(self : Table) -> Array[(Value, Value)] {
  let result = []
  for at, value in self.sequence {
    if !(value is Nil) {
      result.push((Integer(at.to_int64() + 1L), value))
    }
  }
  for entry in self.entries {
    if !(entry.1 is Nil) {
      result.push(entry)
    }
  }
  result
}
