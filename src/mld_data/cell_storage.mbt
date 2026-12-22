// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/cell_storage.hpp

///|
pub type ValueOffset = UInt64

///|
pub type BoundaryOffset = UInt64

///|
pub type BoundarySize = UInt32

///|
pub const INVALID_VALUE_OFFSET : ValueOffset = 18446744073709551615UL

///|
pub const INVALID_BOUNDARY_OFFSET : BoundaryOffset = 18446744073709551615UL

///|
pub(all) struct CellData {
  mut value_offset : ValueOffset
  mut source_boundary_offset : BoundaryOffset
  mut destination_boundary_offset : BoundaryOffset
  mut num_source_nodes : BoundarySize
  mut num_destination_nodes : BoundarySize
}

///|
pub fn CellData::new() -> CellData {
  {
    value_offset: INVALID_VALUE_OFFSET,
    source_boundary_offset: INVALID_BOUNDARY_OFFSET,
    destination_boundary_offset: INVALID_BOUNDARY_OFFSET,
    num_source_nodes: 0U,
    num_destination_nodes: 0U,
  }
}

///|
pub impl @io.Bytewise for CellData with fn byte_width() {
  32
}

///|
pub impl @io.Bytewise for CellData with fn to_bytes(value) {
  let bytes = FixedArray::make(32, b'\x00')
  bytes.unsafe_write_uint64_le(0, value.value_offset)
  bytes.unsafe_write_uint64_le(8, value.source_boundary_offset)
  bytes.unsafe_write_uint64_le(16, value.destination_boundary_offset)
  bytes.unsafe_write_uint32_le(24, value.num_source_nodes)
  bytes.unsafe_write_uint32_le(28, value.num_destination_nodes)
  Bytes::from_array(bytes[:])
}

///|
pub impl @io.Bytewise for CellData with fn encode(value, target, expected_width) {
  if expected_width is Some(width) && width != 32 {
    raise @base.exception("invalid serialized width")
  }
  target.write_uint64_le(value.value_offset)
  target.write_uint64_le(value.source_boundary_offset)
  target.write_uint64_le(value.destination_boundary_offset)
  target.write_uint_le(value.num_source_nodes)
  target.write_uint_le(value.num_destination_nodes)
}

///|
pub impl @io.Bytewise for CellData with fn from_bytes(bytes) {
  if bytes.length() != 32 {
    raise @base.exception("invalid cell data width")
  }
  {
    value_offset: bytes.unsafe_read_uint64_le(0),
    source_boundary_offset: bytes.unsafe_read_uint64_le(8),
    destination_boundary_offset: bytes.unsafe_read_uint64_le(16),
    num_source_nodes: bytes.unsafe_read_uint32_le(24),
    num_destination_nodes: bytes.unsafe_read_uint32_le(28),
  }
}

///|
pub struct CellRange[T] {
  values : @base.VectorView[T]
  start : UInt64
  stride : Int32
  count : Int32
}

///|
fn[T] make_cell_range(
  values : @base.VectorView[T],
  start : UInt64,
  stride : Int32,
  count : Int32,
) -> CellRange[T] {
  { values, start, stride, count, }
}

///|
pub fn[T] CellRange::length(self : CellRange[T]) -> Int32 {
  self.count
}

///|
pub fn[T] CellRange::size(self : CellRange[T]) -> Int32 {
  self.count
}

///|
pub fn[T] CellRange::empty(self : CellRange[T]) -> Bool {
  self.count == 0
}

///|
pub fn[T] CellRange::is_empty(self : CellRange[T]) -> Bool {
  self.count == 0
}

///|
pub fn[T] CellRange::front(self : CellRange[T]) -> T {
  self[0]
}

///|
pub fn[T] CellRange::back(self : CellRange[T]) -> T {
  self[self.count - 1]
}

///|
fn[T] CellRange::value_index(self : CellRange[T], index : Int32) -> Int32 {
  let size = self.values.size().to_uint64()
  let relative = index.to_uint64() * self.stride.to_uint64()
  guard index >= 0 &&
    index < self.count &&
    self.start <= size &&
    relative < size - self.start else {
    abort("cell range index out of bounds")
  }
  (self.start + relative).to_int()
}

///|
#alias("_[_]")
pub fn[T] CellRange::get(self : CellRange[T], index : Int32) -> T {
  self.values[self.value_index(index)]
}

///|
#alias("_[_]=_")
pub fn[T] CellRange::set(self : CellRange[T], index : Int32, value : T) -> Unit {
  self.values[self.value_index(index)] = value
}

///|
pub fn[T] CellRange::to_array(self : CellRange[T]) -> Array[T] {
  Array::makei(self.count, index => self.get(index))
}

///|
pub fn[T] CellRange::data(self : CellRange[T]) -> ArrayView[T] {
  if self.count == 0 {
    return self.values.data()[:0]
  }
  if self.stride == 1 {
    let start = self.start.to_int()
    return self.values.data()[start:start + self.count]
  }
  self.to_array()[:]
}

///|
pub fn[T] CellRange::at(
  self : CellRange[T],
  index : Int32,
) -> T raise @base.Exception {
  guard index >= 0 && index < self.count else {
    raise @base.exception("cell range index out of bounds")
  }
  self[index]
}

///|
pub fn[T] CellRange::set_at(
  self : CellRange[T],
  index : Int32,
  value : T,
) -> Unit raise @base.Exception {
  guard index >= 0 && index < self.count else {
    raise @base.exception("cell range index out of bounds")
  }
  self[index] = value
}

///|
pub fn[T] CellRange::iter(self : CellRange[T]) -> Iter[T] {
  let mut index = 0
  Iter(
    () => {
      if index >= self.count {
        return None
      }
      let value = self[index]
      index += 1
      Some(value)
    },
    size_hint=self.count,
  )
}

///|
pub struct ConstCellRange[T] {
  priv range : CellRange[T]
}

///|
// A read-only matrix row. The boundary lookup is performed once when the row
// is created, and all metrics use the same start, stride, and count.
pub struct CellRow {
  priv weights : @base.VectorView[@base.EdgeWeight]
  priv durations : @base.VectorView[@base.EdgeDuration]
  priv distances : @base.VectorView[@base.EdgeDistance]
  priv nodes : ArrayView[@base.NodeID]
  priv start : UInt64
  priv stride : Int32
  priv count : Int32
}

///|
pub fn CellRow::length(self : CellRow) -> Int32 {
  self.count
}

///|
pub fn CellRow::size(self : CellRow) -> Int32 {
  self.count
}

///|
pub fn CellRow::empty(self : CellRow) -> Bool {
  self.count == 0
}

///|
pub fn CellRow::nodes(self : CellRow) -> ArrayView[@base.NodeID] {
  self.nodes
}

///|
fn CellRow::value_index(self : CellRow, index : Int32) -> Int32 {
  let size = self.weights.size().to_uint64()
  let relative = index.to_uint64() * self.stride.to_uint64()
  guard index >= 0 &&
    index < self.count &&
    self.start <= size &&
    relative < size - self.start else {
    abort("cell row index out of bounds")
  }
  (self.start + relative).to_int()
}

///|
pub fn CellRow::weight(self : CellRow, index : Int32) -> @base.EdgeWeight {
  self.weights[self.value_index(index)]
}

///|
pub fn CellRow::duration(self : CellRow, index : Int32) -> @base.EdgeDuration {
  self.durations[self.value_index(index)]
}

///|
pub fn CellRow::distance(self : CellRow, index : Int32) -> @base.EdgeDistance {
  self.distances[self.value_index(index)]
}

///|
pub fn CellRow::metrics_are_consistent(self : CellRow) -> Bool {
  self.weights.size() == self.durations.size() &&
  self.weights.size() == self.distances.size() &&
  self.count <= self.weights.size() &&
  self.count <= self.durations.size() &&
  self.count <= self.distances.size()
}

///|
pub fn[T] ConstCellRange::size(self : ConstCellRange[T]) -> Int32 {
  self.range.size()
}

///|
pub fn[T] ConstCellRange::is_empty(self : ConstCellRange[T]) -> Bool {
  self.range.is_empty()
}

///|
pub fn[T] ConstCellRange::front(self : ConstCellRange[T]) -> T {
  self.range.front()
}

///|
pub fn[T] ConstCellRange::back(self : ConstCellRange[T]) -> T {
  self.range.back()
}

///|
pub fn[T] ConstCellRange::data(self : ConstCellRange[T]) -> ArrayView[T] {
  self.range.data()
}

///|
pub fn[T] ConstCellRange::length(self : ConstCellRange[T]) -> Int32 {
  self.range.length()
}

///|
pub fn[T] ConstCellRange::empty(self : ConstCellRange[T]) -> Bool {
  self.range.empty()
}

///|
#alias("_[_]")
pub fn[T] ConstCellRange::get(self : ConstCellRange[T], index : Int32) -> T {
  self.range[index]
}

///|
pub fn[T] ConstCellRange::at(
  self : ConstCellRange[T],
  index : Int32,
) -> T raise @base.Exception {
  self.range.at(index)
}

///|
pub fn[T] ConstCellRange::iter(self : ConstCellRange[T]) -> Iter[T] {
  self.range.iter()
}

///|
pub fn[T] ConstCellRange::to_array(self : ConstCellRange[T]) -> Array[T] {
  self.range.to_array()
}

///|
pub struct Cell {
  priv value_offset : ValueOffset
  priv weights : @base.VectorView[@base.EdgeWeight]
  priv durations : @base.VectorView[@base.EdgeDuration]
  priv distances : @base.VectorView[@base.EdgeDistance]
  priv source_boundary : ArrayView[@base.NodeID]
  priv destination_boundary : ArrayView[@base.NodeID]
  priv has_metric : Bool
}

///|
pub struct ConstCell {
  priv cell : Cell
}

///|
fn boundary_slice(
  nodes : @base.VectorView[@base.NodeID],
  offset : BoundaryOffset,
  count : BoundarySize,
) -> ArrayView[@base.NodeID] {
  if count == 0U {
    nodes.data()[:0]
  } else {
    guard offset <= nodes.size().to_uint64() &&
      count.to_uint64() <= nodes.size().to_uint64() - offset else {
      abort("cell boundary index out of bounds")
    }
    let start = offset.to_int()
    nodes.data()[start:start + count.reinterpret_as_int()]
  }
}

///|
pub fn Cell::new(
  data : CellData,
  weights : @base.VectorView[@base.EdgeWeight],
  durations : @base.VectorView[@base.EdgeDuration],
  distances : @base.VectorView[@base.EdgeDistance],
  source_boundary : @base.VectorView[@base.NodeID],
  destination_boundary : @base.VectorView[@base.NodeID],
) -> Cell {
  {
    value_offset: data.value_offset,
    weights: weights.copy(),
    durations: durations.copy(),
    distances: distances.copy(),
    source_boundary: boundary_slice(
      source_boundary,
      data.source_boundary_offset,
      data.num_source_nodes,
    ),
    destination_boundary: boundary_slice(
      destination_boundary,
      data.destination_boundary_offset,
      data.num_destination_nodes,
    ),
    has_metric: true,
  }
}

///|
pub fn Cell::unfilled(
  data : CellData,
  source_boundary : @base.VectorView[@base.NodeID],
  destination_boundary : @base.VectorView[@base.NodeID],
) -> Cell {
  let cell = Cell::new(
    data,
    @base.VectorView::new([]),
    @base.VectorView::new([]),
    @base.VectorView::new([]),
    source_boundary,
    destination_boundary,
  )
  { ..cell, has_metric: false, }
}

///|
pub fn ConstCell::new(
  data : CellData,
  weights : @base.VectorView[@base.EdgeWeight],
  durations : @base.VectorView[@base.EdgeDuration],
  distances : @base.VectorView[@base.EdgeDistance],
  source_boundary : @base.VectorView[@base.NodeID],
  destination_boundary : @base.VectorView[@base.NodeID],
) -> ConstCell {
  {
    cell: Cell::new(
      data, weights, durations, distances, source_boundary, destination_boundary,
    ),
  }
}

///|
pub fn ConstCell::unfilled(
  data : CellData,
  source_boundary : @base.VectorView[@base.NodeID],
  destination_boundary : @base.VectorView[@base.NodeID],
) -> ConstCell {
  { cell: Cell::unfilled(data, source_boundary, destination_boundary), }
}

///|
fn[T] Cell::out_range(
  self : Cell,
  values : @base.VectorView[T],
  node : @base.NodeID,
) -> CellRange[T] {
  let mut row = -1
  for index in 0..<self.source_boundary.length() {
    if self.source_boundary[index] == node {
      row = index
      break
    }
  }
  if row < 0 || !self.has_metric {
    make_cell_range(values, 0, 1, 0)
  } else {
    make_cell_range(
      values,
      self.value_offset +
      row.to_uint64() * self.destination_boundary.length().to_uint64(),
      1,
      self.destination_boundary.length(),
    )
  }
}

///|
fn[T] Cell::in_range(
  self : Cell,
  values : @base.VectorView[T],
  node : @base.NodeID,
) -> CellRange[T] {
  let mut column = -1
  for index in 0..<self.destination_boundary.length() {
    if self.destination_boundary[index] == node {
      column = index
      break
    }
  }
  if column < 0 || !self.has_metric {
    make_cell_range(values, 0, 1, 0)
  } else {
    make_cell_range(
      values,
      self.value_offset + column.to_uint64(),
      self.destination_boundary.length(),
      self.source_boundary.length(),
    )
  }
}

///|
pub fn Cell::get_out_weight(
  self : Cell,
  node : @base.NodeID,
) -> CellRange[@base.EdgeWeight] {
  self.out_range(self.weights, node)
}

///|
pub fn Cell::get_in_weight(
  self : Cell,
  node : @base.NodeID,
) -> CellRange[@base.EdgeWeight] {
  self.in_range(self.weights, node)
}

///|
pub fn Cell::get_out_duration(
  self : Cell,
  node : @base.NodeID,
) -> CellRange[@base.EdgeDuration] {
  self.out_range(self.durations, node)
}

///|
pub fn Cell::get_in_duration(
  self : Cell,
  node : @base.NodeID,
) -> CellRange[@base.EdgeDuration] {
  self.in_range(self.durations, node)
}

///|
pub fn Cell::get_out_distance(
  self : Cell,
  node : @base.NodeID,
) -> CellRange[@base.EdgeDistance] {
  self.out_range(self.distances, node)
}

///|
pub fn Cell::get_in_distance(
  self : Cell,
  node : @base.NodeID,
) -> CellRange[@base.EdgeDistance] {
  self.in_range(self.distances, node)
}

///|
pub fn Cell::get_source_nodes(self : Cell) -> ArrayView[@base.NodeID] {
  self.source_boundary
}

///|
pub fn Cell::get_number_of_source_nodes(self : Cell) -> BoundarySize {
  self.source_boundary.length().reinterpret_as_uint()
}

///|
pub fn Cell::get_destination_nodes(self : Cell) -> ArrayView[@base.NodeID] {
  self.destination_boundary
}

///|
pub fn Cell::get_number_of_destination_nodes(self : Cell) -> BoundarySize {
  self.destination_boundary.length().reinterpret_as_uint()
}

///|
pub fn ConstCell::get_out_weight(
  self : ConstCell,
  node : @base.NodeID,
) -> ConstCellRange[@base.EdgeWeight] {
  { range: self.cell.get_out_weight(node), }
}

///|
pub fn ConstCell::get_in_weight(
  self : ConstCell,
  node : @base.NodeID,
) -> ConstCellRange[@base.EdgeWeight] {
  { range: self.cell.get_in_weight(node), }
}

///|
pub fn ConstCell::get_out_duration(
  self : ConstCell,
  node : @base.NodeID,
) -> ConstCellRange[@base.EdgeDuration] {
  { range: self.cell.get_out_duration(node), }
}

///|
pub fn ConstCell::get_in_duration(
  self : ConstCell,
  node : @base.NodeID,
) -> ConstCellRange[@base.EdgeDuration] {
  { range: self.cell.get_in_duration(node), }
}

///|
pub fn ConstCell::get_out_distance(
  self : ConstCell,
  node : @base.NodeID,
) -> ConstCellRange[@base.EdgeDistance] {
  { range: self.cell.get_out_distance(node), }
}

///|
pub fn ConstCell::get_in_distance(
  self : ConstCell,
  node : @base.NodeID,
) -> ConstCellRange[@base.EdgeDistance] {
  { range: self.cell.get_in_distance(node), }
}

///|
pub fn ConstCell::get_source_nodes(self : ConstCell) -> ArrayView[@base.NodeID] {
  self.cell.get_source_nodes()
}

///|
pub fn ConstCell::get_destination_nodes(
  self : ConstCell,
) -> ArrayView[@base.NodeID] {
  self.cell.get_destination_nodes()
}

///|
pub fn ConstCell::get_number_of_source_nodes(self : ConstCell) -> BoundarySize {
  self.cell.get_number_of_source_nodes()
}

///|
pub fn ConstCell::get_number_of_destination_nodes(
  self : ConstCell,
) -> BoundarySize {
  self.cell.get_number_of_destination_nodes()
}

///|
pub impl CellStatistics for ConstCell with fn source_nodes(self) {
  self.get_source_nodes().to_owned()
}

///|
pub impl CellStatistics for ConstCell with fn destination_nodes(self) {
  self.get_destination_nodes().to_owned()
}

///|
pub struct CellStorageImpl {
  priv mut source_boundary : @base.Vector[@base.NodeID]
  priv mut destination_boundary : @base.Vector[@base.NodeID]
  priv mut cells : @base.Vector[CellData]
  priv mut level_to_cell_offset : @base.Vector[UInt64]
}

///|
pub type CellStorage = CellStorageImpl

///|
pub struct CellStorageView {
  priv source_boundary : @base.VectorView[@base.NodeID]
  priv destination_boundary : @base.VectorView[@base.NodeID]
  priv cells : @base.VectorView[CellData]
  priv level_to_cell_offset : @base.VectorView[UInt64]
}

///|
pub fn CellStorageImpl::new() -> CellStorageImpl {
  {
    source_boundary: @base.Vector::new(),
    destination_boundary: @base.Vector::new(),
    cells: @base.Vector::new(),
    level_to_cell_offset: @base.Vector::new(),
  }
}

///|
fn CellStorageImpl::from_parts(
  source_boundary : Array[@base.NodeID],
  destination_boundary : Array[@base.NodeID],
  cells : Array[CellData],
  level_to_cell_offset : Array[UInt64],
) -> CellStorageImpl {
  {
    source_boundary: @base.Vector::new(data=source_boundary),
    destination_boundary: @base.Vector::new(data=destination_boundary),
    cells: @base.Vector::new(data=cells),
    level_to_cell_offset: @base.Vector::new(data=level_to_cell_offset),
  }
}

///|
#valtype
priv struct BoundaryNode {
  node : UInt32
  cell : Int32
  source : Bool
  destination : Bool
}

///|

///|
pub(open) trait CellStorageGraph {
  fn get_number_of_nodes(Self) -> Int32
  fn for_each_adjacent_edge(
    Self,
    @base.NodeID,
    (@base.NodeID, Bool, Bool) -> Unit,
  ) -> Unit
}

///|
pub impl CellStorageGraph for DynamicEdgeBasedGraph with fn get_number_of_nodes(
  self,
) {
  self.get_number_of_nodes()
}

///|
pub impl CellStorageGraph for DynamicEdgeBasedGraph with fn for_each_adjacent_edge(
  self,
  node,
  visit,
) {
  let adjacency = self.graph.node_array[node.reinterpret_as_int()]
  let slots = self.graph.edge_list
  for index in adjacency.first_edge..<(adjacency.first_edge + adjacency.edges) {
    let slot = slots[index]
    let data = slot.data.unwrap().base
    visit(slot.target, data.forward, data.backward)
  }
}

///|
pub fn[Graph : CellStorageGraph] CellStorageImpl::from_partition(
  partition : MultiLevelPartition,
  graph : Graph,
) -> CellStorageImpl raise @base.Exception {
  let offsets : Array[UInt64] = []
  let mut number_of_cells = 0UL
  let levels = partition.get_number_of_levels().to_int()
  for level in 1..<levels {
    offsets.push(number_of_cells)
    number_of_cells += partition
      .get_number_of_cells(level.to_byte())
      .to_uint64()
  }
  offsets.push(number_of_cells)
  guard number_of_cells <= 2147483647UL else {
    raise @base.exception("cell storage exceeds array capacity")
  }
  let cells = Array::makei(number_of_cells.to_int(), _ => CellData::new())
  if levels <= 1 {
    return CellStorageImpl::from_parts([], [], cells, offsets)
  }

  // A bit per level records whether any edge leaves the cell or gives
  // the node an internal forward/backward connection at that level.
  let boundaries : FixedArray[Array[BoundaryNode]] = FixedArray::makei(
    levels - 1,
    _ => [],
  )
  let masks = partition.level_data.lidx_to_mask
  let packed = partition.partition
  let all_levels = (1U << (levels - 1)) - 1U
  let mut current = 0UL
  let mut outside = 0U
  let mut sources = 0U
  let mut destinations = 0U
  fn visit(other : UInt32, forward : Bool, backward : Bool) -> Unit {
    let difference = current ^ packed[other.reinterpret_as_int()]
    let mut internal = all_levels
    if difference != 0UL {
      for level in 0..<(levels - 1) {
        if (difference & masks[level]) != 0UL {
          internal = internal ^ (1U << level)
        }
      }
      outside = outside | (all_levels ^ internal)
    }
    if forward {
      sources = sources | internal
    }
    if backward {
      destinations = destinations | internal
    }
  }
  for node in 0..<graph.get_number_of_nodes() {
    current = packed[node]
    outside = 0U
    sources = 0U
    destinations = 0U
    let node_id = node.reinterpret_as_uint()
    graph.for_each_adjacent_edge(node_id, visit)
    while outside != 0U {
      let level = outside.ctz()
      outside = outside & (outside - 1U)
      let cell_id = partition.get_cell((level + 1).to_byte(), node_id)
      let index = offsets[level].to_int() + cell_id.reinterpret_as_int()
      let source = (sources & (1U << level)) != 0U
      let destination = (destinations & (1U << level)) != 0U
      boundaries[level].push({
        node: node_id,
        cell: index,
        source,
        destination,
      })
      if source {
        cells[index].num_source_nodes += 1U
      }
      if destination || !source {
        cells[index].num_destination_nodes += 1U
      }
    }
  }

  // Prefix sums give each cell a contiguous slice. Replay nodes in their
  // original order, using the counts as cursors, leaving empty offsets invalid.
  let mut value_offset = 0UL
  let mut source_count = 0
  let mut destination_count = 0
  for cell in cells {
    cell.value_offset = value_offset
    value_offset += cell.num_source_nodes.to_uint64() *
      cell.num_destination_nodes.to_uint64()
    if cell.num_source_nodes != 0U {
      cell.source_boundary_offset = source_count.to_uint64()
      source_count += cell.num_source_nodes.reinterpret_as_int()
      cell.num_source_nodes = 0U
    }
    if cell.num_destination_nodes != 0U {
      cell.destination_boundary_offset = destination_count.to_uint64()
      destination_count += cell.num_destination_nodes.reinterpret_as_int()
      cell.num_destination_nodes = 0U
    }
  }
  let source_boundary = Array::make(source_count, 0U)
  let destination_boundary = Array::make(destination_count, 0U)
  let mut unconnected = 0UL
  for level, entries in boundaries {
    for entry in entries {
      let cell = cells[entry.cell]
      if entry.source {
        source_boundary[cell.source_boundary_offset.to_int() +
        cell.num_source_nodes.reinterpret_as_int()] = entry.node
        cell.num_source_nodes += 1U
      }
      if entry.destination || !entry.source {
        destination_boundary[cell.destination_boundary_offset.to_int() +
        cell.num_destination_nodes.reinterpret_as_int()] = entry.node
        cell.num_destination_nodes += 1U
      }
      if !entry.source && !entry.destination {
        unconnected += 1UL
        let cell_id = entry.cell - offsets[level].to_int()
        @base.Log::new(@base.LogWarning)
        .write(
          "Found unconnected boundary node \{entry.node}(\{cell_id}) on level \{level + 1}",
        )
        .flush()
      }
    }
  }
  if unconnected > 0UL {
    @base.Log::new(@base.LogWarning)
    .write(
      "Node needs to either have incoming or outgoing edges in cell. Number of unconnected nodes is \{unconnected}",
    )
    .flush()
  }
  CellStorageImpl::from_parts(
    source_boundary, destination_boundary, cells, offsets,
  )
}

///|
pub fn CellStorageView::new() -> CellStorageView {
  {
    source_boundary: @base.VectorView::new([]),
    destination_boundary: @base.VectorView::new([]),
    cells: @base.VectorView::new([]),
    level_to_cell_offset: @base.VectorView::new([]),
  }
}

///|
pub fn CellStorageView::from_views(
  source_boundary : @base.VectorView[@base.NodeID],
  destination_boundary : @base.VectorView[@base.NodeID],
  cells : @base.VectorView[CellData],
  level_to_cell_offset : @base.VectorView[UInt64],
) -> CellStorageView {
  {
    source_boundary: source_boundary.copy(),
    destination_boundary: destination_boundary.copy(),
    cells: cells.copy(),
    level_to_cell_offset: level_to_cell_offset.copy(),
  }
}

///|
pub fn CellStorageImpl::view(self : CellStorageImpl) -> CellStorageView {
  CellStorageView::from_views(
    self.source_boundary.view(),
    self.destination_boundary.view(),
    self.cells.view(),
    self.level_to_cell_offset.view(),
  )
}

///|
fn cell_data_at(
  cells : @base.VectorView[CellData],
  offsets : @base.VectorView[UInt64],
  level : @base.LevelID,
  id : @base.CellID,
) -> CellData {
  let index = level_id_to_index(level)
  let start = offsets[index]
  let end = offsets[index + 1]
  guard start <= end &&
    end <= cells.size().to_uint64() &&
    id.to_uint64() < end - start else {
    abort("cell index out of bounds")
  }
  cells[(start + id.to_uint64()).to_int()]
}

///|
fn make_cell_row(
  data : CellData,
  metric : CellMetricView,
  source_boundary : @base.VectorView[@base.NodeID],
  destination_boundary : @base.VectorView[@base.NodeID],
  node : @base.NodeID,
  forward : Bool,
) -> CellRow {
  let boundary = if forward {
    boundary_slice(
      destination_boundary,
      data.destination_boundary_offset,
      data.num_destination_nodes,
    )
  } else {
    boundary_slice(
      source_boundary,
      data.source_boundary_offset,
      data.num_source_nodes,
    )
  }
  let lookup = if forward {
    boundary_slice(
      source_boundary,
      data.source_boundary_offset,
      data.num_source_nodes,
    )
  } else {
    boundary_slice(
      destination_boundary,
      data.destination_boundary_offset,
      data.num_destination_nodes,
    )
  }
  let mut row = -1
  for index in 0..<lookup.length() {
    if lookup[index] == node {
      row = index
      break
    }
  }
  let count = boundary.length()
  let start = if row < 0 {
    0UL
  } else if forward {
    data.value_offset + row.to_uint64() * count.to_uint64()
  } else {
    data.value_offset + row.to_uint64()
  }
  {
    weights: metric.weights,
    durations: metric.durations,
    distances: metric.distances,
    nodes: if row < 0 || data.value_offset == INVALID_VALUE_OFFSET {
      boundary[:0]
    } else {
      boundary
    },
    start,
    stride: if forward {
      1
    } else {
      data.num_destination_nodes.to_int()
    },
    count: if row < 0 || data.value_offset == INVALID_VALUE_OFFSET {
      0
    } else {
      count
    },
  }
}

///|
fn make_cell_metric(
  cells : @base.VectorView[CellData],
) -> CellMetric raise @base.Exception {
  if cells.empty() {
    return CellMetric::new()
  }
  let last = cells[cells.size() - 1]
  let entries = last.num_source_nodes.to_uint64() *
    last.num_destination_nodes.to_uint64()
  let capacity = 2147483647UL
  guard last.value_offset < capacity && entries < capacity - last.value_offset else {
    raise @base.exception("cell metric exceeds array capacity")
  }
  let length = (last.value_offset + entries).to_int() + 1
  CellMetricImpl::new(
    weights=@base.Vector::new(
      data=Array::make(length, @base.invalid_edge_weight),
    ),
    durations=@base.Vector::new(
      data=Array::make(length, @base.maximal_edge_duration),
    ),
    distances=@base.Vector::new(
      data=Array::make(length, @base.invalid_edge_distance),
    ),
  )
}

///|
pub fn CellStorageImpl::make_metric(
  self : CellStorageImpl,
) -> CellMetric raise @base.Exception {
  make_cell_metric(self.cells.view())
}

///|
pub fn CellStorageView::make_metric(
  self : CellStorageView,
) -> CellMetric raise @base.Exception {
  make_cell_metric(self.cells)
}

///|
pub fn CellStorageImpl::get_unfilled_cell(
  self : CellStorageImpl,
  level : @base.LevelID,
  id : @base.CellID,
) -> ConstCell {
  self.view().get_unfilled_cell(level, id)
}

///|
pub fn CellStorageImpl::get_cell(
  self : CellStorageImpl,
  metric : CellMetric,
  level : @base.LevelID,
  id : @base.CellID,
) -> Cell {
  Cell::new(
    cell_data_at(self.cells.view(), self.level_to_cell_offset.view(), level, id),
    metric.weights,
    metric.durations,
    metric.distances,
    self.source_boundary.view(),
    self.destination_boundary.view(),
  )
}

///|
pub fn CellStorageImpl::get_const_cell(
  self : CellStorageImpl,
  metric : CellMetric,
  level : @base.LevelID,
  id : @base.CellID,
) -> ConstCell {
  { cell: self.get_cell(metric, level, id), }
}

///|
pub fn CellStorageView::get_unfilled_cell(
  self : CellStorageView,
  level : @base.LevelID,
  id : @base.CellID,
) -> ConstCell {
  ConstCell::unfilled(
    cell_data_at(self.cells, self.level_to_cell_offset, level, id),
    self.source_boundary,
    self.destination_boundary,
  )
}

///|
pub fn CellStorageView::get_cell(
  self : CellStorageView,
  metric : CellMetricView,
  level : @base.LevelID,
  id : @base.CellID,
) -> ConstCell {
  ConstCell::new(
    cell_data_at(self.cells, self.level_to_cell_offset, level, id),
    metric.weights,
    metric.durations,
    metric.distances,
    self.source_boundary,
    self.destination_boundary,
  )
}

///|
pub fn CellStorageView::get_out_row(
  self : CellStorageView,
  metric : CellMetricView,
  level : @base.LevelID,
  id : @base.CellID,
  node : @base.NodeID,
) -> CellRow {
  make_cell_row(
    cell_data_at(self.cells, self.level_to_cell_offset, level, id),
    metric,
    self.source_boundary,
    self.destination_boundary,
    node,
    true,
  )
}

///|
pub fn CellStorageView::get_in_row(
  self : CellStorageView,
  metric : CellMetricView,
  level : @base.LevelID,
  id : @base.CellID,
  node : @base.NodeID,
) -> CellRow {
  make_cell_row(
    cell_data_at(self.cells, self.level_to_cell_offset, level, id),
    metric,
    self.source_boundary,
    self.destination_boundary,
    node,
    false,
  )
}

///|

///|
pub impl CellStorageStatistics for CellStorageImpl with fn unfilled_cell(
  self,
  level,
  id,
) {
  self.get_unfilled_cell(level.to_byte(), id)
}

///|
pub impl CellStorageStatistics for CellStorageView with fn unfilled_cell(
  self,
  level,
  id,
) {
  self.get_unfilled_cell(level.to_byte(), id)
}

///|
pub impl PartitionStatistics for MultiLevelPartitionImpl with fn number_of_levels(
  self,
) {
  self.get_number_of_levels().to_int()
}

///|
pub impl PartitionStatistics for MultiLevelPartitionImpl with fn number_of_cells(
  self,
  level,
) {
  self.get_number_of_cells(level.to_byte())
}

///|
pub impl PartitionStatistics for MultiLevelPartitionView with fn number_of_levels(
  self,
) {
  self.get_number_of_levels().to_int()
}

///|
pub impl PartitionStatistics for MultiLevelPartitionView with fn number_of_cells(
  self,
  level,
) {
  self.get_number_of_cells(level.to_byte())
}

///|
pub fn write_cell_storage(
  writer : @io.TarFileWriter,
  name : String,
  storage : CellStorageImpl,
) -> Unit raise {
  write_cell_storage_view(writer, name, storage.view())
}

///|
pub fn write_cell_storage_view(
  writer : @io.TarFileWriter,
  name : String,
  storage : CellStorageView,
) -> Unit raise {
  @io.write_tar_vector_view(
    writer,
    name + "/source_boundary",
    storage.source_boundary,
  )
  @io.write_tar_vector_view(
    writer,
    name + "/destination_boundary",
    storage.destination_boundary,
  )
  @io.write_tar_vector_view(writer, name + "/cells", storage.cells)
  @io.write_tar_vector_view(
    writer,
    name + "/level_to_cell_offset",
    storage.level_to_cell_offset,
  )
}

///|
fn load_cell_storage(
  reader : @io.TarFileReader,
  name : String,
) -> CellStorageImpl raise {
  let source = read_partition_vector(reader, name + "/source_boundary")
  let destination = read_partition_vector(
    reader,
    name + "/destination_boundary",
  )
  let cells = read_partition_vector(reader, name + "/cells")
  let offsets = read_partition_vector(reader, name + "/level_to_cell_offset")
  CellStorageImpl::from_parts(source, destination, cells, offsets)
}

///|
pub fn read_cell_storage(
  reader : @io.TarFileReader,
  name : String,
  storage : CellStorageImpl,
) -> Unit raise {
  let loaded = load_cell_storage(reader, name)
  storage.source_boundary = loaded.source_boundary
  storage.destination_boundary = loaded.destination_boundary
  storage.cells = loaded.cells
  storage.level_to_cell_offset = loaded.level_to_cell_offset
}

///|
fn[T] copy_cell_storage_vector(
  destination : @base.VectorView[T],
  source : @base.Vector[T],
) -> Unit {
  destination.reset_length(source.size())
  for index, value in source.view().data() {
    destination[index] = value
  }
}

///|
pub fn read_cell_storage_view(
  reader : @io.TarFileReader,
  name : String,
  storage : CellStorageView,
) -> Unit raise {
  let loaded = load_cell_storage(reader, name)
  guard loaded.source_boundary.size() <= storage.source_boundary.size() &&
    loaded.destination_boundary.size() <= storage.destination_boundary.size() &&
    loaded.cells.size() <= storage.cells.size() &&
    loaded.level_to_cell_offset.size() <= storage.level_to_cell_offset.size() else {
    raise @base.exception("Trying to resize a view to a larger size.")
  }
  copy_cell_storage_vector(storage.source_boundary, loaded.source_boundary)
  copy_cell_storage_vector(
    storage.destination_boundary,
    loaded.destination_boundary,
  )
  copy_cell_storage_vector(storage.cells, loaded.cells)
  copy_cell_storage_vector(
    storage.level_to_cell_offset,
    loaded.level_to_cell_offset,
  )
}

///|
pub impl PartitionerSerialization for CellStorageImpl with fn read_archive(
  self,
  reader,
  name,
) {
  read_cell_storage(reader, name, self)
}

///|
pub impl PartitionerSerialization for CellStorageView with fn read_archive(
  self,
  reader,
  name,
) {
  read_cell_storage_view(reader, name, self)
}

///|
pub impl PartitionerSerialization for CellStorageImpl with fn write_archive(
  self,
  writer,
  name,
) {
  write_cell_storage(writer, name, self)
}

///|
pub impl PartitionerSerialization for CellStorageView with fn write_archive(
  self,
  writer,
  name,
) {
  write_cell_storage_view(writer, name, self)
}
