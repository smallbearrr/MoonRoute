// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/suppress_mode_handler.hpp, src/guidance/suppress_mode_handler.cpp

///|
/// Suppresses turn instructions while continuing on a train or ferry.
pub struct SuppressModeHandler {
  priv context : IntersectionHandlerContext
}

///|
pub fn SuppressModeHandler::new(
  context : IntersectionHandlerContext,
) -> SuppressModeHandler {
  { context, }
}

///|
pub fn SuppressModeHandler::can_process(
  self : SuppressModeHandler,
  _node : @base.NodeID,
  via_edge : @base.EdgeID,
  intersection : ArrayView[@model.ConnectedRoad],
) -> Bool {
  let context = self.context
  let in_mode = context.annotation(context.edge_data(via_edge)).travel_mode
  let suppress_in_mode = in_mode == @model.TRAVEL_MODE_TRAIN ||
    in_mode == @model.TRAVEL_MODE_FERRY
  let all_share_mode = intersection.all(road => {
    context.annotation(context.edge_data(road.eid)).travel_mode == in_mode
  })
  suppress_in_mode && all_share_mode
}

///|
pub impl IntersectionHandler for SuppressModeHandler with fn can_process(
  self,
  node,
  via_edge,
  intersection,
) {
  self.can_process(node, via_edge, intersection)
}

///|
pub impl IntersectionHandler for SuppressModeHandler with fn process_owned(
  _self,
  _node,
  _via_edge,
  intersection,
) {
  for road in intersection {
    road.instruction = @model.TurnInstruction::new(
      @model.NoTurn,
      road.instruction.direction_modifier,
    )
  }
  intersection
}
