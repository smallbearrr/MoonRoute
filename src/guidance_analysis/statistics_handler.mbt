// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/statistics_handler.hpp

///|
pub struct StatisticsHandler {
  priv type_counts : Map[@model.TurnTypeEnum, UInt64]
  priv modifier_counts : Map[@model.DirectionModifierEnum, UInt64]
  priv mut closed : Bool
}

///|
pub fn StatisticsHandler::new(
  _context : IntersectionHandlerContext,
) -> StatisticsHandler {
  { type_counts: Map([]), modifier_counts: Map([]), closed: false, }
}

///|
pub fn StatisticsHandler::can_process(
  _self : StatisticsHandler,
  _node : @base.NodeID,
  _via_edge : @base.EdgeID,
  _intersection : ArrayView[@model.ConnectedRoad],
) -> Bool {
  true
}

///|
pub impl IntersectionHandler for StatisticsHandler with fn can_process(
  self,
  node,
  via_edge,
  intersection,
) {
  self.can_process(node, via_edge, intersection)
}

///|
pub impl IntersectionHandler for StatisticsHandler with fn process_owned(
  self,
  _node,
  _via_edge,
  intersection,
) {
  for road in intersection {
    if road.entry_allowed {
      let type_ = road.instruction.type_
      let modifier = road.instruction.direction_modifier
      self.type_counts[type_] = self.type_counts.get(type_).unwrap_or(0UL) + 1UL
      self.modifier_counts[modifier] = self.modifier_counts
        .get(modifier)
        .unwrap_or(0UL) +
        1UL
    }
  }
  intersection
}

///|
/// Emits the final histograms once. Call with defer when owning the handler for a scope.
pub fn StatisticsHandler::close(self : StatisticsHandler) -> Unit {
  if self.closed {
    return
  }
  self.closed = true
  log_instruction_histogram(
    self.type_counts,
    "types",
    @model.internalInstructionTypeToString,
  )
  log_instruction_histogram(
    self.modifier_counts,
    "modifiers",
    @model.instructionModifierToString,
  )
}

///|
fn log_instruction_histogram(
  counts : Map[Byte, UInt64],
  category : String,
  name : (Byte) -> String,
) -> Unit {
  let mut total = 0UL
  for count in counts.values() {
    total += count
  }
  @base.Log::new(@base.LogInfo)
  .write("Assigned \{total} turn instruction \{category}:")
  .flush()
  let keys = counts.keys().to_array()
  keys.sort()
  for key in keys {
    let count = counts[key]
    if count > 0UL {
      let percent = format_instruction_percent(count, total)
      @base.Log::new(@base.LogInfo)
      .write("  \{name(key)}: \{count} (\{percent}%)")
      .flush()
    }
  }
}

///|
fn format_instruction_percent(count : UInt64, total : UInt64) -> String {
  // Compute the ratio in single precision, then format the percentage to two places.
  let ratio = Float::from_uint64(count) / Float::from_uint64(total)
  let scaled = ratio.to_double() * 100.0 * 100.0
  let whole = scaled.to_int()
  let fraction = scaled - whole.to_double()
  let rounded = if fraction > 0.5 || (fraction == 0.5 && whole % 2 != 0) {
    whole + 1
  } else {
    whole
  }
  let decimals = rounded % 100
  let decimal_text = if decimals < 10 { "0\{decimals}" } else { "\{decimals}" }
  "\{rounded / 100}.\{decimal_text}"
}
