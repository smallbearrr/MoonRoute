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
  priv sequence : Array[RuntimeValue]
  mut boundary : Int64
  positions : Map[TableKey, Int32]
  priv string_positions : Map[Bytes, Int32]
  priv mut even_field : Int32
  priv mut odd_field : Int32
  priv keys : Array[Value]
  priv values : Array[RuntimeValue]
  mut metatable : Table?
  priv mut frozen_name : String?
}

///|
#derive(Hash)
pub enum TableKey {
  BoolKey(Bool)
  IntKey(Int64)
  FloatKey(UInt64)
  StringKey(Bytes)
  ObjectKey(UInt64)
}

///|
pub impl Eq for TableKey with fn equal(self, other) {
  match (self, other) {
    (BoolKey(left), BoolKey(right)) => left == right
    (IntKey(left), IntKey(right)) => left == right
    (FloatKey(left), FloatKey(right)) => left == right
    (StringKey(left), StringKey(right)) =>
      physical_equal(left, right) || left == right
    (ObjectKey(left), ObjectKey(right)) => left == right
    _ => false
  }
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
  Table::with_capacity(size, 0)
}

///|
fn Table::with_capacity(array_size : Int32, hash_size : Int32) -> Table {
  {
    id: new_identity(),
    sequence: Array::make(array_size, nil_operand),
    boundary: 0L,
    positions: Map([], capacity=0),
    string_positions: Map([], capacity=hash_size),
    even_field: -1,
    odd_field: -1,
    keys: Array(capacity=hash_size),
    values: Array(capacity=hash_size),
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
  self.get_operand(key).to_value()
}

///|
fn Table::get_operand(self : Table, key : Value) -> RuntimeValue {
  if key is String(bytes) {
    return self.get_bytes_operand(bytes)
  }
  let key = normalize_key(key)
  if key is Integer(index) &&
    index > 0L &&
    index <= self.sequence.length().to_int64() {
    return self.sequence[index.to_int() - 1]
  }
  match table_key(key) {
    Some(hash) =>
      match self.positions.get(hash) {
        Some(index) => self.values[index]
        None => nil_operand
      }
    None => nil_operand
  }
}

///|
// Route all slot bindings (including moves during a rebuild) through here.
// A previous slot can still hold an equal key after its binding changes.
fn[K : Hash + Eq] Table::bind_slot(
  self : Table,
  positions : Map[K, Int32],
  hash : K,
  slot : Int32,
) -> Unit {
  self.even_field = -1
  self.odd_field = -1
  positions.set(hash, slot)
}

///|
fn[K : Hash + Eq] Table::set_hash(
  self : Table,
  positions : Map[K, Int32],
  hash : K,
  key : Value,
  value : RuntimeValue,
) -> Unit {
  match positions.get(hash) {
    Some(index) => self.values[index] = value
    None =>
      if !value.is_nil() {
        self.bind_slot(positions, hash, self.keys.length())
        self.keys.push(key)
        self.values.push(value)
      }
  }
}

///|
pub fn Table::set(
  self : Table,
  key : Value,
  value : Value,
) -> Unit raise LuaError {
  self.set_operand(key, RuntimeValue::from_value(value))
}

///|
fn Table::set_operand(
  self : Table,
  key : Value,
  value : RuntimeValue,
) -> Unit raise LuaError {
  if self.frozen_name is Some(name) {
    raise LuaError(Value::str("\{name} is read-only"), "")
  }
  if key is String(bytes) {
    self.set_hash(self.string_positions, bytes, key, value)
    return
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
      self.values[old] = nil_operand
      if !value.is_nil() {
        self.positions.remove(hash)
      }
    }
    if at < self.sequence.length() {
      self.sequence[at] = value
    } else if !value.is_nil() {
      self.sequence.push(value)
      while self.positions.get(IntKey(self.sequence.length().to_int64() + 1L))
            is Some(next) {
        let value = self.values[next]
        if value.is_nil() {
          break
        }
        self.values[next] = nil_operand
        self.positions.remove(IntKey(self.sequence.length().to_int64() + 1L))
        self.sequence.push(value)
      }
    }
    if value.is_nil() && index == self.boundary {
      while self.boundary > 0L &&
            self.sequence[self.boundary.to_int() - 1].is_nil() {
        self.boundary -= 1L
      }
    } else if !value.is_nil() && index > self.boundary {
      self.boundary = self.sequence.length().to_int64().max(index)
      while self.sequence[self.boundary.to_int() - 1].is_nil() {
        self.boundary -= 1L
      }
    }
    return
  }
  self.set_hash(self.positions, hash, key, value)
}

///|
pub fn Table::get_str(self : Table, key : String) -> Value {
  self.get_bytes(@utf8.encode(key))
}

///|
fn Table::get_bytes(self : Table, key : Bytes) -> Value {
  self.get_bytes_operand(key).to_value()
}

///|
fn Table::get_bytes_operand(self : Table, key : Bytes) -> RuntimeValue {
  match self.string_positions.get(key) {
    Some(index) => self.values[index]
    None => nil_operand
  }
}

///|
// The receiver owns both hints. Split by key length parity to avoid
// replacing a repeatedly used field on every alternating access.
fn Table::get_field_operand(
  self : Table,
  key : Bytes,
  hashes? : @ref.Ref[Int32],
) -> RuntimeValue {
  // An empty proxy still goes through the caller's live metatable lookup.
  let size = self.keys.length()
  if size == 0 {
    return nil_operand
  }
  let even = key.length() % 2 == 0
  let slot = if even { self.even_field } else { self.odd_field }
  if slot >= 0 &&
    slot < size &&
    slot < self.values.length() &&
    self.keys[slot] is String(stored) &&
    stored == key {
    let value = self.values[slot]
    if !(value is { kind: OtherOperand, fallback: Nil, .. }) {
      return value
    }
  }
  // Resolve tombstones through the index before falling back to __index.
  if hashes is Some(counter) {
    counter.val += 1
  }
  let slot = self.string_positions.get_or_default(key, -1)
  if slot < 0 {
    return nil_operand
  }
  let value = self.values[slot]
  if !(value is { kind: OtherOperand, fallback: Nil, .. }) {
    if even {
      self.even_field = slot
    } else {
      self.odd_field = slot
    }
  }
  value
}

///|
pub fn Table::set_str(self : Table, key : String, value : Value) -> Unit {
  if self.frozen_name is Some(_) {
    return
  }
  self.set_bytes(@utf8.encode(key), RuntimeValue::from_value(value))
}

///|
fn Table::set_bytes(self : Table, key : Bytes, value : RuntimeValue) -> Unit {
  self.set_hash(self.string_positions, key, String(key), value)
}

///|
fn Table::set_bytes_operand(
  self : Table,
  key : Bytes,
  value : RuntimeValue,
) -> Unit raise LuaError {
  if self.frozen_name is Some(name) {
    raise LuaError(Value::str("\{name} is read-only"), "")
  }
  self.set_bytes(key, value)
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
      let position = if normalized is String(bytes) {
        self.string_positions.get(bytes)
      } else {
        table_key(normalized).bind(fn(hash) { self.positions.get(hash) })
      }
      match position {
        Some(position) => hash_start = position + 1
        None => raise LuaError(Value::str("invalid key to 'next'"), "")
      }
    }
  }
  for at = array_start; at < self.sequence.length(); at = at + 1 {
    let value = self.sequence[at]
    if !value.is_nil() {
      return Some((Integer(at.to_int64() + 1L), value.to_value()))
    }
  }
  for at = hash_start; at < self.keys.length(); at = at + 1 {
    let value = self.values[at]
    if !value.is_nil() {
      return Some((self.keys[at], value.to_value()))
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
    if !value.is_nil() {
      result.push((Integer(at.to_int64() + 1L), value.to_value()))
    }
  }
  for at, value in self.values {
    if !value.is_nil() {
      result.push((self.keys[at], value.to_value()))
    }
  }
  result
}

///|
test "table literal hash entries reserve their expected capacity" {
  let table = Table::with_capacity(2, 12)
  assert_eq(table.keys.length(), 0)
  assert_true(table.keys.capacity() >= 12)
  assert_eq(table.values.length(), 0)
  assert_true(table.values.capacity() >= 12)
}
