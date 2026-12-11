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
  let raw : ResultType = self.data.at(id + offset)
  @utf8.decode(raw) catch {
    _ => ""
  }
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
