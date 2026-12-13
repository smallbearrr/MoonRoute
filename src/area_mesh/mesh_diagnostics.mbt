// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/area/area_mesher.hpp, src/extractor/area/area_mesher.cpp

///|
fn AreaMesher::emit_debug_nodes(
  self : AreaMesher,
  nodes : @area_core.NodeRefSet,
  class : String,
  output : @osmium.Buffer,
) -> Unit {
  for node in nodes {
    ignore(
      output.add_node(
        id=self.next_debug_node_id,
        version=1U,
        location=@osmium.Location::{ x: node.location.x, y: node.location.y, },
        tags=[("osrm:debug:class", class)],
      ),
    )
    self.next_debug_node_id -= 1L
  }
}

///|
fn debug_directory() -> String {
  for name in ["TMPDIR", "TMP", "TEMP", "TEMPDIR"] {
    if @sys.fs_getenv(name) is Some(path) && !path.is_empty() {
      return path
    }
  }
  if @sys.vfs_enabled() {
    "."
  } else {
    "/tmp"
  }
}

///|
fn write_xml_attribute(output : StringBuilder, value : String) -> Unit {
  for char in value {
    match char {
      '&' => output.write_string("&amp;")
      '<' => output.write_string("&lt;")
      '>' => output.write_string("&gt;")
      '"' => output.write_string("&quot;")
      '\'' => output.write_string("&apos;")
      '\t' => output.write_string("&#9;")
      '\n' => output.write_string("&#10;")
      '\r' => output.write_string("&#13;")
      _ => output.write_char(char)
    }
  }
}

///|
fn write_debug_mesh(
  basename : String,
  area_id : String,
  segments : @sorted_set.SortedSet[@area_core.OsmiumSegment],
  ways : MeshWays,
  first_id : Int64,
) -> Unit raise {
  let path = "\{debug_directory()}/\{basename}-\{area_id}.osm"
  let writer = @io.FileWriter::new(path, HasNoFingerprint)
  errdefer (writer.close() catch { _ => () })

  let buffer = @osmium.Buffer::new()
  // Snapshots have their own ID sequence and do not increment the way count.
  ignore(ways.emit(segments, buffer, first_id))

  let xml = StringBuilder()
  xml.write_string(
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<osm version=\"0.6\">\n",
  )
  for way in buffer.ways() {
    xml.write_string("  <way id=\"\{way.id}\" version=\"\{way.version}\">\n")
    for node in way.nodes {
      xml.write_string("    <nd ref=\"\{node.ref}\"/>\n")
    }
    for tag in way.tags.iter() {
      xml.write_string("    <tag k=\"")
      write_xml_attribute(xml, tag.key)
      xml.write_string("\" v=\"")
      write_xml_attribute(xml, tag.value)
      xml.write_string("\"/>\n")
    }
    xml.write_string("  </way>\n")
  }
  xml.write_string("</osm>\n")
  writer.write_bytes(@utf8.encode(xml.to_string())[:])
  writer.close()
}
