// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/string_table.hpp

///|
pub type IndexedData = @ds.IndexedData

///|
/// The raw result returned by an indexed string lookup.
pub type ResultType = @ds.ResultType

///|
pub type StringTableResultType = ResultType

///|
/// The byte value stored in the string table.
pub type StringTableValueType = @ds.ValueType

///|
pub struct StringTable {
  data : @ds.IndexedDataView
}

///|
pub type StringTableView = StringTable

///|
pub type StringTableImpl = StringTable

///|
pub fn StringTable::default() -> StringTable raise @base.Exception {
  { data: @ds.IndexedDataView::default(), }
}

///|
pub fn StringTable::new(data : @ds.IndexedData) -> StringTable {
  { data: data.view(), }
}

///|
pub fn StringTable::from_view(data : @ds.IndexedDataView) -> StringTableView {
  { data, }
}

///|
fn StringTable::get_string(
  self : StringTable,
  id : @base.StringViewID,
  offset : UInt32,
) -> String {
  if id == @base.INVALID_STRINGVIEWID {
    return ""
  }
  @utf8.decode(Bytes::from_array(self.get_string_view(id, offset))[:]) catch {
    _ => ""
  }
}

///|
fn StringTable::get_string_view(
  self : StringTable,
  id : @base.StringViewID,
  offset : UInt32,
) -> ArrayView[Byte] {
  if id == @base.INVALID_STRINGVIEWID {
    []
  } else {
    self.data.at_view(id + offset)
  }
}

///|
fn StringTable::same_string(
  self : StringTable,
  lhs_id : @base.StringViewID,
  rhs_id : @base.StringViewID,
  offset : UInt32,
) -> Bool {
  if lhs_id == rhs_id {
    return true
  }
  let lhs = self.get_string_view(lhs_id, offset)
  let rhs = self.get_string_view(rhs_id, offset)
  if lhs.length() != rhs.length() {
    return false
  }
  for index in 0..<lhs.length() {
    if lhs[index] != rhs[index] {
      return false
    }
  }
  true
}

///|
pub fn StringTable::get_name_for_id(
  self : StringTable,
  id : @base.StringViewID,
) -> String {
  self.get_string(id, 0U)
}

///|
pub fn StringTable::get_destinations_for_id(
  self : StringTable,
  id : @base.StringViewID,
) -> String {
  self.get_string(id, 1U)
}

///|
pub fn StringTable::get_pronunciation_for_id(
  self : StringTable,
  id : @base.StringViewID,
) -> String {
  self.get_string(id, 2U)
}

///|
pub fn StringTable::get_ref_for_id(
  self : StringTable,
  id : @base.StringViewID,
) -> String {
  self.get_string(id, 3U)
}

///|
pub fn StringTable::get_exits_for_id(
  self : StringTable,
  id : @base.StringViewID,
) -> String {
  self.get_string(id, 4U)
}

///|
pub fn StringTable::write(
  self : StringTable,
  writer : @ds.ArchiveWriter,
  name : String,
) -> Unit raise {
  self.data.write(writer, name)
}

///|
pub fn StringTable::read(
  reader : @ds.ArchiveReader,
  name : String,
) -> StringTable raise {
  { data: @ds.IndexedDataView::read(reader, name), }
}
