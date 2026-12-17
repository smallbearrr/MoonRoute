// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_data_container.hpp

///|
#valtype
pub(all) struct TurnData {
  turn_instruction : TurnInstruction
  lane_data_id : @base.LaneDataID
  entry_class_id : @base.EntryClassID
  pre_turn_bearing : TurnBearing
  post_turn_bearing : TurnBearing
}

///|
pub struct TurnDataContainerImpl {
  priv mut turn_instructions : Array[TurnInstruction]
  priv mut lane_data_ids : Array[@base.LaneDataID]
  priv mut entry_class_ids : Array[@base.EntryClassID]
  priv mut pre_turn_bearings : Array[TurnBearing]
  priv mut post_turn_bearings : Array[TurnBearing]
}

///|
pub struct TurnDataContainer {
  priv data : TurnDataContainerImpl
}

///|
pub type TurnDataExternalContainer = TurnDataContainer

///|
pub struct TurnDataView {
  priv data : TurnDataContainerImpl
}

///|
pub fn TurnDataContainerImpl::new() -> TurnDataContainerImpl {
  {
    turn_instructions: [],
    lane_data_ids: [],
    entry_class_ids: [],
    pre_turn_bearings: [],
    post_turn_bearings: [],
  }
}

///|
pub fn TurnDataContainerImpl::from_arrays(
  turn_instructions : Array[TurnInstruction],
  lane_data_ids : Array[@base.LaneDataID],
  entry_class_ids : Array[@base.EntryClassID],
  pre_turn_bearings : Array[TurnBearing],
  post_turn_bearings : Array[TurnBearing],
) -> TurnDataContainerImpl {
  {
    turn_instructions,
    lane_data_ids,
    entry_class_ids,
    pre_turn_bearings,
    post_turn_bearings,
  }
}

///|
pub fn TurnDataContainer::new() -> TurnDataContainer {
  { data: TurnDataContainerImpl::new(), }
}

///|
pub fn TurnDataView::new(
  turn_instructions : Array[TurnInstruction],
  lane_data_ids : Array[@base.LaneDataID],
  entry_class_ids : Array[@base.EntryClassID],
  pre_turn_bearings : Array[TurnBearing],
  post_turn_bearings : Array[TurnBearing],
) -> TurnDataView {
  {
    data: TurnDataContainerImpl::from_arrays(
      turn_instructions, lane_data_ids, entry_class_ids, pre_turn_bearings, post_turn_bearings,
    ),
  }
}

///|
pub fn TurnDataContainer::from_arrays(
  turn_instructions : Array[TurnInstruction],
  lane_data_ids : Array[@base.LaneDataID],
  entry_class_ids : Array[@base.EntryClassID],
  pre_turn_bearings : Array[TurnBearing],
  post_turn_bearings : Array[TurnBearing],
) -> TurnDataContainer {
  {
    data: TurnDataContainerImpl::from_arrays(
      turn_instructions, lane_data_ids, entry_class_ids, pre_turn_bearings, post_turn_bearings,
    ),
  }
}

///|
pub fn TurnDataContainerImpl::get_entry_class_id(
  self : TurnDataContainerImpl,
  id : @base.EdgeID,
) -> @base.EntryClassID {
  self.entry_class_ids[id.to_int()]
}

///|
pub fn TurnDataContainerImpl::get_pre_turn_bearing(
  self : TurnDataContainerImpl,
  id : @base.EdgeID,
) -> TurnBearing {
  self.pre_turn_bearings[id.to_int()]
}

///|
pub fn TurnDataContainerImpl::get_post_turn_bearing(
  self : TurnDataContainerImpl,
  id : @base.EdgeID,
) -> TurnBearing {
  self.post_turn_bearings[id.to_int()]
}

///|
pub fn TurnDataContainerImpl::get_lane_data_id(
  self : TurnDataContainerImpl,
  id : @base.EdgeID,
) -> @base.LaneDataID {
  self.lane_data_ids[id.to_int()]
}

///|
pub fn TurnDataContainerImpl::has_lane_data(
  self : TurnDataContainerImpl,
  id : @base.EdgeID,
) -> Bool {
  @base.INVALID_LANE_DATAID != self.lane_data_ids[id.to_int()]
}

///|
pub fn TurnDataContainerImpl::get_turn_instruction(
  self : TurnDataContainerImpl,
  id : @base.EdgeID,
) -> TurnInstruction {
  self.turn_instructions[id.to_int()]
}

///|
pub fn TurnDataContainer::get_entry_class_id(
  self : TurnDataContainer,
  id : @base.EdgeID,
) -> @base.EntryClassID {
  self.data.get_entry_class_id(id)
}

///|
pub fn TurnDataView::get_entry_class_id(
  self : TurnDataView,
  id : @base.EdgeID,
) -> @base.EntryClassID {
  self.data.get_entry_class_id(id)
}

///|
pub fn TurnDataContainer::get_pre_turn_bearing(
  self : TurnDataContainer,
  id : @base.EdgeID,
) -> TurnBearing {
  self.data.get_pre_turn_bearing(id)
}

///|
pub fn TurnDataView::get_pre_turn_bearing(
  self : TurnDataView,
  id : @base.EdgeID,
) -> TurnBearing {
  self.data.get_pre_turn_bearing(id)
}

///|
pub fn TurnDataContainer::get_post_turn_bearing(
  self : TurnDataContainer,
  id : @base.EdgeID,
) -> TurnBearing {
  self.data.get_post_turn_bearing(id)
}

///|
pub fn TurnDataView::get_post_turn_bearing(
  self : TurnDataView,
  id : @base.EdgeID,
) -> TurnBearing {
  self.data.get_post_turn_bearing(id)
}

///|
pub fn TurnDataContainer::get_lane_data_id(
  self : TurnDataContainer,
  id : @base.EdgeID,
) -> @base.LaneDataID {
  self.data.get_lane_data_id(id)
}

///|
pub fn TurnDataView::get_lane_data_id(
  self : TurnDataView,
  id : @base.EdgeID,
) -> @base.LaneDataID {
  self.data.get_lane_data_id(id)
}

///|
pub fn TurnDataContainer::has_lane_data(
  self : TurnDataContainer,
  id : @base.EdgeID,
) -> Bool {
  self.data.has_lane_data(id)
}

///|
pub fn TurnDataView::has_lane_data(
  self : TurnDataView,
  id : @base.EdgeID,
) -> Bool {
  self.data.has_lane_data(id)
}

///|
pub fn TurnDataContainer::get_turn_instruction(
  self : TurnDataContainer,
  id : @base.EdgeID,
) -> TurnInstruction {
  self.data.get_turn_instruction(id)
}

///|
pub fn TurnDataView::get_turn_instruction(
  self : TurnDataView,
  id : @base.EdgeID,
) -> TurnInstruction {
  self.data.get_turn_instruction(id)
}

///|
pub fn TurnDataContainer::push_back(
  self : TurnDataContainer,
  data : TurnData,
) -> Unit {
  self.data.turn_instructions.push(data.turn_instruction)
  self.data.lane_data_ids.push(data.lane_data_id)
  self.data.entry_class_ids.push(data.entry_class_id)
  self.data.pre_turn_bearings.push(data.pre_turn_bearing)
  self.data.post_turn_bearings.push(data.post_turn_bearing)
}

///|
pub fn TurnDataContainer::append(
  self : TurnDataContainer,
  others : ArrayView[TurnData],
) -> Unit {
  for other in others {
    self.push_back(other)
  }
}

///|
pub fn TurnDataContainerImpl::read(
  self : TurnDataContainerImpl,
  reader : () -> (
    Array[TurnInstruction],
    Array[@base.LaneDataID],
    Array[@base.EntryClassID],
    Array[TurnBearing],
    Array[TurnBearing],
  ) raise,
) -> Unit raise {
  let (
    turn_instructions,
    lane_data_ids,
    entry_class_ids,
    pre_turn_bearings,
    post_turn_bearings,
  ) = reader()
  self.turn_instructions = turn_instructions
  self.lane_data_ids = lane_data_ids
  self.entry_class_ids = entry_class_ids
  self.pre_turn_bearings = pre_turn_bearings
  self.post_turn_bearings = post_turn_bearings
}

///|
pub fn TurnDataContainerImpl::write(
  self : TurnDataContainerImpl,
  writer : (
    ArrayView[TurnInstruction],
    ArrayView[@base.LaneDataID],
    ArrayView[@base.EntryClassID],
    ArrayView[TurnBearing],
    ArrayView[TurnBearing],
  ) -> Unit raise,
) -> Unit raise {
  writer(
    self.turn_instructions[:],
    self.lane_data_ids[:],
    self.entry_class_ids[:],
    self.pre_turn_bearings[:],
    self.post_turn_bearings[:],
  )
}

///|
pub fn TurnDataContainer::read(
  self : TurnDataContainer,
  reader : () -> (
    Array[TurnInstruction],
    Array[@base.LaneDataID],
    Array[@base.EntryClassID],
    Array[TurnBearing],
    Array[TurnBearing],
  ) raise,
) -> Unit raise {
  self.data.read(reader)
}

///|
pub fn TurnDataView::read(
  self : TurnDataView,
  reader : () -> (
    Array[TurnInstruction],
    Array[@base.LaneDataID],
    Array[@base.EntryClassID],
    Array[TurnBearing],
    Array[TurnBearing],
  ) raise,
) -> Unit raise {
  self.data.read(reader)
}

///|
pub fn TurnDataContainer::write(
  self : TurnDataContainer,
  writer : (
    ArrayView[TurnInstruction],
    ArrayView[@base.LaneDataID],
    ArrayView[@base.EntryClassID],
    ArrayView[TurnBearing],
    ArrayView[TurnBearing],
  ) -> Unit raise,
) -> Unit raise {
  self.data.write(writer)
}

///|
pub fn TurnDataView::write(
  self : TurnDataView,
  writer : (
    ArrayView[TurnInstruction],
    ArrayView[@base.LaneDataID],
    ArrayView[@base.EntryClassID],
    ArrayView[TurnBearing],
    ArrayView[TurnBearing],
  ) -> Unit raise,
) -> Unit raise {
  self.data.write(writer)
}
