// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/view_factory.hpp

///|
fn with_view_blocks(
  blocks : ArrayView[(String, @io.Block)],
  run : (@io.SharedDataIndex) -> Unit raise,
) -> Unit raise {
  let directory = "src/storage/.test-view-factory-\{@sys.shm_process_id()}"
  let project : UInt16 = 60004
  let old_directory = @sys.fs_getenv("SHM_LOCK_DIR")
  @sys.fs_setenv("SHM_LOCK_DIR", Some(directory))
  defer {
    if region_exists(project) {
      let _ = remove(project) catch { _ => false }
    }
    let _ = @sys.fileio_remove(directory + "/osrm-60004.lock")
    let _ = @sys.fs_rmdir(directory)
    @sys.fs_setenv("SHM_LOCK_DIR", old_directory)
  }
  let layout = @io.ContiguousDataLayout::new()
  for block in blocks {
    let (name, value) = block
    layout.set_block(name, value)
  }
  let memory = make_shared_memory(project, size=layout.get_size_of_layout())
  defer (memory.close() catch { _ => () })
  run(
    @io.SharedDataIndex::new([
      { memory_ptr: memory.ptr().reinterpret_as_uint64(), layout, },
    ]),
  )
}

///|
test "view factory copies named blocks and publishes the active span explicitly" {
  with_view_blocks(
    [
      ("words", @io.Block::with_byte_size(2UL, 8UL)),
      ("empty", @io.Block::default()),
      ("flags", @io.Block::with_byte_size(65UL, 16UL)),
      ("ids/packed", @io.Block::with_byte_size(2UL, 16UL)),
    ],
    index => {
      let words : @base.VectorView[UInt32] = @base.VectorView::new(
        [999U, 0x01020304U, 23U, 999U],
        offset=1,
        length=2,
      )
      write_block_from_view(index, "words", words)
      let first : @base.VectorView[UInt32] = make_vector_view(index, "words")
      let second : @base.VectorView[UInt32] = make_vector_view(index, "words")
      assert_eq(first.data().to_owned(), [0x01020304U, 23U])
      first[0] = 77U
      let unpublished : @base.VectorView[UInt32] = make_vector_view(
        index, "words",
      )
      assert_eq(unpublished[0], 0x01020304U)
      write_block_from_view(index, "words", first)
      let published : @base.VectorView[UInt32] = make_vector_view(
        index, "words",
      )
      assert_eq(published.data().to_owned(), [77U, 23U])
      assert_eq(second.data().to_owned(), [0x01020304U, 23U])

      let empty : @base.VectorView[UInt32] = make_vector_view(index, "empty")
      assert_true(empty.empty())
      write_block_from_view(index, "empty", empty)
      assert_true(make_bool_vector_view(index, "empty").empty())

      let flag_bytes = @io.Bytewise::to_bytes([0x8000000000000000UL, 1UL])
      let address = index.get_block_ptr("flags").reinterpret_as_int64()
      @sys.shm_write(address, 0, flag_bytes, flag_bytes.length())
      let flags = make_bool_vector_view(index, "flags")
      assert_eq(flags.size(), 65)
      assert_true(!flags.at(0))
      assert_true(flags.at(63))
      assert_true(flags.at(64))
      flags[64] = false
      assert_true(make_bool_vector_view(index, "flags").at(64))

      write_block_from_view(
        index,
        "ids/packed",
        @base.VectorView::new([0UL, 0UL]),
      )
      let ids = make_osm_ids_view(index, "ids")
      assert_eq(ids.size(), 0xffffffffffffffffUL)
      let bounded = ids.with_size(2)
      bounded[1] = @base.to_alias(0x123456789aUL)
      assert_eq(bounded[1].value(), 0x123456789aUL)
      assert_eq(make_osm_ids_view(index, "ids")[1].value(), 0UL)
      write_block_from_view(index, "ids/packed", bounded.data())
      assert_eq(make_osm_ids_view(index, "ids")[1].value(), 0x123456789aUL)
    },
  )
}

///|
test "turn data keeps each decoded snapshot after a shared block write" {
  with_view_blocks(
    [
      ("turn/lane_data_ids", @io.Block::with_byte_size(1UL, 2UL)),
      ("turn/turn_instructions", @io.Block::with_byte_size(1UL, 1UL)),
      ("turn/entry_class_ids", @io.Block::with_byte_size(1UL, 2UL)),
      ("turn/pre_turn_bearings", @io.Block::with_byte_size(1UL, 1UL)),
      ("turn/post_turn_bearings", @io.Block::with_byte_size(1UL, 1UL)),
    ],
    index => {
      let before = @model.TurnInstruction::new(@model.Turn, @model.Left)
      let after = @model.TurnInstruction::new(@model.Turn, @model.Right)
      let instructions = @base.VectorView::new([before])
      write_block_from_view(index, "turn/turn_instructions", instructions)
      let first = make_turn_data_view(index, "turn")
      let second = make_turn_data_view(index, "turn")
      instructions[0] = after
      write_block_from_view(index, "turn/turn_instructions", instructions)
      assert_eq(first.get_turn_instruction(0), before)
      assert_eq(second.get_turn_instruction(0), before)
      assert_eq(
        make_turn_data_view(index, "turn").get_turn_instruction(0),
        after,
      )
    },
  )
}
