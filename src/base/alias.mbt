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
pub(all) struct Alias[T, Tag](T)

///|
pub fn[T, Tag] Alias::value(self : Alias[T, Tag]) -> T {
  self.0
}

///|
pub fn[Tag] Alias::mul_double(
  self : Alias[Double, Tag],
  other : Double,
) -> Alias[Double, Tag] {
  Alias(self.0 * other)
}

///|
pub fn[Tag] Alias::div_double(
  self : Alias[Double, Tag],
  other : Double,
) -> Alias[Double, Tag] {
  Alias(self.0 / other)
}

///|
pub fn[T, FromTag, ToTag] alias_cast(
  value : Alias[T, FromTag],
) -> Alias[T, ToTag] {
  Alias(value.0)
}

///|
pub fn[T, Tag] from_alias(value : Alias[T, Tag]) -> T {
  value.0
}

///|
pub fn[T, Tag] to_alias(value : T) -> Alias[T, Tag] {
  Alias(value)
}

///|
pub impl[T : Add, Tag] Add for Alias[T, Tag] with fn add(self, other) {
  Alias(self.0 + other.0)
}

///|
pub impl[T : Sub, Tag] Sub for Alias[T, Tag] with fn sub(self, other) {
  Alias(self.0 - other.0)
}

///|
pub impl[T : Mul, Tag] Mul for Alias[T, Tag] with fn mul(self, other) {
  Alias(self.0 * other.0)
}

///|
pub impl[T : Div, Tag] Div for Alias[T, Tag] with fn div(self, other) {
  Alias(self.0 / other.0)
}

///|
pub impl[T : Neg, Tag] Neg for Alias[T, Tag] with fn neg(self) {
  Alias(-self.0)
}

///|
pub impl[T : BitAnd, Tag] BitAnd for Alias[T, Tag] with fn land(self, other) {
  Alias(self.0 & other.0)
}

///|
pub impl[T : BitOr, Tag] BitOr for Alias[T, Tag] with fn lor(self, other) {
  Alias(self.0 | other.0)
}

///|
pub impl[T : Compare + Eq, Tag] Eq for Alias[T, Tag] with fn equal(self, other) {
  self.0 == other.0
}

///|
pub impl[T : Compare, Tag] Compare for Alias[T, Tag] with fn compare(
  self,
  other,
) {
  self.0.compare(other.0)
}

///|
pub impl[T : Hash, Tag] Hash for Alias[T, Tag] with fn hash_combine(
  self,
  hasher,
) {
  self.0.hash_combine(hasher)
}

///|
pub fn[T : Hash, Tag] hash(value : Alias[T, Tag]) -> Int32 {
  Hash::hash(value)
}
