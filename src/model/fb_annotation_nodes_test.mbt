// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/fb_annotation_nodes.cpp

///|
test "unit_tests/library/fb_annotation_nodes.cpp::fb_annotation_nodes_64bit_roundtrip" {
  let inputs : Array[UInt64] = [
    0UL,
    1UL,
    1UL << 33,
    1UL << 34,
    (1UL << 34) + 1UL,
    20000000000UL,
    1UL << 35,
    @model.MAX_PACKED_OSM_NODE_ID - 1UL,
    @model.MAX_PACKED_OSM_NODE_ID,
  ]
  let ids = @model.PackedOSMIDs::new()
  for input in inputs {
    ids.push_back(@base.to_alias(input))
  }

  let entries : Map[String, Bytes] = Map([])
  let writer : @ds.ArchiveWriter = {
    write_bytes: (_, _) => fail("expected a 64-bit archive entry"),
    write_words32: (_, _) => fail("expected a 64-bit archive entry"),
    write_words64: (name, words) => {
      entries[name] = @io.Bytewise::to_bytes(words.to_array())
    },
  }
  let reader : @ds.ArchiveReader = {
    read_bytes: _ => fail("expected a 64-bit archive entry"),
    read_words32: (_, _) => fail("expected a 64-bit archive entry"),
    read_words64: (name, count) => {
      guard entries.get(name) is Some(bytes) else {
        fail("missing archive entry \{name}")
      }
      let words : Array[UInt64] = @io.Bytewise::from_bytes(bytes[:])
      assert_eq(words.length(), count)
      words
    },
  }
  ids.write(writer, "nodes")
  let nodes = @model.PackedOSMIDs::read(reader, "nodes")
  assert_eq(nodes.size(), inputs.length())
  for index, value in inputs {
    assert_eq(nodes[index].value(), value)
  }
}
