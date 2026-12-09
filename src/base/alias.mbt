// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/alias.hpp
//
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
//

///|
pub(all) struct Alias[T, Tag] {
  __value : T
  _tag : Tag?
}

///|
pub fn[T, Tag] Alias::value(self : Alias[T, Tag]) -> T {
  self.__value
}

///|
pub fn[Tag] Alias::mul_double(
  self : Alias[Double, Tag],
  other : Double,
) -> Alias[Double, Tag] {
  { __value: self.__value * other, _tag: None, }
}

///|
pub fn[Tag] Alias::div_double(
  self : Alias[Double, Tag],
  other : Double,
) -> Alias[Double, Tag] {
  { __value: self.__value / other, _tag: None, }
}

///|
pub fn[T, FromTag, ToTag] alias_cast(
  value : Alias[T, FromTag],
) -> Alias[T, ToTag] {
  { __value: value.__value, _tag: None, }
}

///|
pub fn[T, Tag] from_alias(value : Alias[T, Tag]) -> T {
  value.__value
}

///|
pub fn[T, Tag] to_alias(value : T) -> Alias[T, Tag] {
  { __value: value, _tag: None, }
}

///|
pub impl[T : Add, Tag] Add for Alias[T, Tag] with fn add(self, other) {
  { __value: self.__value + other.__value, _tag: None, }
}

///|
pub impl[T : Sub, Tag] Sub for Alias[T, Tag] with fn sub(self, other) {
  { __value: self.__value - other.__value, _tag: None, }
}

///|
pub impl[T : Mul, Tag] Mul for Alias[T, Tag] with fn mul(self, other) {
  { __value: self.__value * other.__value, _tag: None, }
}

///|
pub impl[T : Div, Tag] Div for Alias[T, Tag] with fn div(self, other) {
  { __value: self.__value / other.__value, _tag: None, }
}

///|
pub impl[T : Neg, Tag] Neg for Alias[T, Tag] with fn neg(self) {
  { __value: -self.__value, _tag: None, }
}

///|
pub impl[T : BitAnd, Tag] BitAnd for Alias[T, Tag] with fn land(self, other) {
  { __value: self.__value & other.__value, _tag: None, }
}

///|
pub impl[T : BitOr, Tag] BitOr for Alias[T, Tag] with fn lor(self, other) {
  { __value: self.__value | other.__value, _tag: None, }
}

///|
pub impl[T : Compare + Eq, Tag] Eq for Alias[T, Tag] with fn equal(self, other) {
  self.__value == other.__value
}

///|
pub impl[T : Compare, Tag] Compare for Alias[T, Tag] with fn compare(
  self,
  other,
) {
  self.__value.compare(other.__value)
}

///|
pub impl[T : Hash, Tag] Hash for Alias[T, Tag] with fn hash_combine(
  self,
  hasher,
) {
  self.__value.hash_combine(hasher)
}

///|
pub fn[T : Hash, Tag] hash(value : Alias[T, Tag]) -> Int32 {
  Hash::hash(value)
}
