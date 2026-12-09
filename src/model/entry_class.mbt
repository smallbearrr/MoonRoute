// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/guidance/entry_class.hpp, src/util/guidance/entry_class.cpp

///|
pub const CAPACITY : UInt32 = 64

///|
#derive(Eq, Compare, Hash, Debug)
pub struct EntryClass {
  mut enabled_entries_flags : UInt64
}

///|
pub fn EntryClass::EntryClass() -> EntryClass {
  { enabled_entries_flags: 0UL, }
}

///|
#alias(EMPTY_ENTRY_CLASS)
pub let empty_entry_class : EntryClass = { enabled_entries_flags: 0UL, }

///|
pub fn EntryClass::activate(self : EntryClass, index : UInt32) -> Bool {
  if index >= CAPACITY {
    return false
  }
  self.enabled_entries_flags = self.enabled_entries_flags |
    (1UL << index.reinterpret_as_int())
  true
}

///|
pub fn EntryClass::allowsEntry(self : EntryClass, index : UInt32) -> Bool {
  if index >= CAPACITY {
    return false
  }
  (self.enabled_entries_flags & (1UL << index.reinterpret_as_int())) != 0UL
}

///|
pub fn EntryClass::hash(self : EntryClass) -> UInt64 {
  self.enabled_entries_flags
}
