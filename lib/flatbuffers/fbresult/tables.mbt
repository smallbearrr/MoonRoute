// MoonRoute infrastructure, no OSRM source.

///|
pub struct ErrorBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn ErrorBuilder::new(fb : @flatbuffers.Builder) -> ErrorBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn ErrorBuilder::add_code(self : ErrorBuilder, value : Offset) -> Unit {
  self.fb.add_offset(0, value)
}

///|
pub fn ErrorBuilder::add_message(self : ErrorBuilder, value : Offset) -> Unit {
  self.fb.add_offset(1, value)
}

///|
pub fn ErrorBuilder::finish(self : ErrorBuilder) -> @flatbuffers.Offset {
  self.fb.end_table()
}

///|
pub struct WaypointBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn WaypointBuilder::new(fb : @flatbuffers.Builder) -> WaypointBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn WaypointBuilder::add_hint(
  self : WaypointBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(0, value)
}

///|
pub fn WaypointBuilder::add_distance(
  self : WaypointBuilder,
  value : Float,
) -> Unit {
  self.fb.add_f32(1, value, 0.0)
}

///|
pub fn WaypointBuilder::add_name(
  self : WaypointBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(2, value)
}

///|
pub fn WaypointBuilder::add_location(
  self : WaypointBuilder,
  value : Position,
) -> Unit {
  self.fb.add_struct(3, position_bytes(value)[:], 4)
}

///|
pub fn WaypointBuilder::add_nodes(
  self : WaypointBuilder,
  value : Uint64Pair,
) -> Unit {
  self.fb.add_struct(4, pair_bytes(value)[:], 8)
}

///|
pub fn WaypointBuilder::add_matchings_index(
  self : WaypointBuilder,
  value : UInt32,
) -> Unit {
  self.fb.add_u32(5, value, 0U)
}

///|
pub fn WaypointBuilder::add_waypoint_index(
  self : WaypointBuilder,
  value : UInt32,
) -> Unit {
  self.fb.add_u32(6, value, 0U)
}

///|
pub fn WaypointBuilder::add_alternatives_count(
  self : WaypointBuilder,
  value : UInt32,
) -> Unit {
  self.fb.add_u32(7, value, 0U)
}

///|
pub fn WaypointBuilder::add_trips_index(
  self : WaypointBuilder,
  value : UInt32,
) -> Unit {
  self.fb.add_u32(8, value, 0U)
}

///|
pub fn WaypointBuilder::finish(self : WaypointBuilder) -> @flatbuffers.Offset {
  self.fb.end_table()
}

///|
pub struct WaypointGroupBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn WaypointGroupBuilder::new(
  fb : @flatbuffers.Builder,
) -> WaypointGroupBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn WaypointGroupBuilder::add_matched(
  self : WaypointGroupBuilder,
  value : Bool,
) -> Unit {
  self.fb.add_bool(0, value, false)
}

///|
pub fn WaypointGroupBuilder::add_waypoints(
  self : WaypointGroupBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(1, value)
}

///|
pub fn WaypointGroupBuilder::add_error(
  self : WaypointGroupBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(2, value)
}

///|
pub fn WaypointGroupBuilder::finish(
  self : WaypointGroupBuilder,
) -> @flatbuffers.Offset {
  self.fb.end_table()
}

///|
pub struct FBResultBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn FBResultBuilder::new(fb : @flatbuffers.Builder) -> FBResultBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn FBResultBuilder::add_error(self : FBResultBuilder, value : Bool) -> Unit {
  self.fb.add_bool(0, value, false)
}

///|
pub fn FBResultBuilder::add_code(
  self : FBResultBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(1, value)
}

///|
pub fn FBResultBuilder::add_data_version(
  self : FBResultBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(2, value)
}

///|
pub fn FBResultBuilder::add_waypoints(
  self : FBResultBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(3, value)
}

///|
pub fn FBResultBuilder::add_routes(
  self : FBResultBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(4, value)
}

///|
pub fn FBResultBuilder::add_table(
  self : FBResultBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(5, value)
}

///|
pub fn FBResultBuilder::add_waypoints_grouped(
  self : FBResultBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(6, value)
}

///|
pub fn FBResultBuilder::finish(self : FBResultBuilder) -> @flatbuffers.Offset {
  self.fb.end_table()
}

///|
pub struct TableResultBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn TableResultBuilder::new(fb : @flatbuffers.Builder) -> TableResultBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn TableResultBuilder::add_durations(
  self : TableResultBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(0, value)
}

///|
pub fn TableResultBuilder::add_rows(
  self : TableResultBuilder,
  value : UInt16,
) -> Unit {
  self.fb.add_u16(1, value, 0)
}

///|
pub fn TableResultBuilder::add_cols(
  self : TableResultBuilder,
  value : UInt16,
) -> Unit {
  self.fb.add_u16(2, value, 0)
}

///|
pub fn TableResultBuilder::add_distances(
  self : TableResultBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(3, value)
}

///|
pub fn TableResultBuilder::add_destinations(
  self : TableResultBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(4, value)
}

///|
pub fn TableResultBuilder::add_fallback_speed_cells(
  self : TableResultBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(5, value)
}

///|
pub fn TableResultBuilder::finish(
  self : TableResultBuilder,
) -> @flatbuffers.Offset {
  self.fb.end_table()
}

///|
pub struct MetadataBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn MetadataBuilder::new(fb : @flatbuffers.Builder) -> MetadataBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn MetadataBuilder::add_datasource_names(
  self : MetadataBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(0, value)
}

///|
pub fn MetadataBuilder::finish(self : MetadataBuilder) -> @flatbuffers.Offset {
  self.fb.end_table()
}

///|
pub struct AnnotationBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn AnnotationBuilder::new(fb : @flatbuffers.Builder) -> AnnotationBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn AnnotationBuilder::add_distance(
  self : AnnotationBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(0, value)
}

///|
pub fn AnnotationBuilder::add_duration(
  self : AnnotationBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(1, value)
}

///|
pub fn AnnotationBuilder::add_datasources(
  self : AnnotationBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(2, value)
}

///|
pub fn AnnotationBuilder::add_nodes(
  self : AnnotationBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(3, value)
}

///|
pub fn AnnotationBuilder::add_weight(
  self : AnnotationBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(4, value)
}

///|
pub fn AnnotationBuilder::add_speed(
  self : AnnotationBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(5, value)
}

///|
pub fn AnnotationBuilder::add_metadata(
  self : AnnotationBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(6, value)
}

///|
pub fn AnnotationBuilder::finish(
  self : AnnotationBuilder,
) -> @flatbuffers.Offset {
  self.fb.end_table()
}

///|
pub struct StepManeuverBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn StepManeuverBuilder::new(
  fb : @flatbuffers.Builder,
) -> StepManeuverBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn StepManeuverBuilder::add_location(
  self : StepManeuverBuilder,
  value : Position,
) -> Unit {
  self.fb.add_struct(0, position_bytes(value)[:], 4)
}

///|
pub fn StepManeuverBuilder::add_bearing_before(
  self : StepManeuverBuilder,
  value : UInt16,
) -> Unit {
  self.fb.add_u16(1, value, 0)
}

///|
pub fn StepManeuverBuilder::add_bearing_after(
  self : StepManeuverBuilder,
  value : UInt16,
) -> Unit {
  self.fb.add_u16(2, value, 0)
}

///|
pub fn StepManeuverBuilder::add_type(
  self : StepManeuverBuilder,
  value : ManeuverType,
) -> Unit {
  self.fb.add_u8(3, maneuver_type_byte(value), b'\x00')
}

///|
pub fn StepManeuverBuilder::add_modifier(
  self : StepManeuverBuilder,
  value : Turn,
) -> Unit {
  self.fb.add_u8(4, turn_byte(value), b'\x00')
}

///|
pub fn StepManeuverBuilder::add_exit(
  self : StepManeuverBuilder,
  value : Byte,
) -> Unit {
  self.fb.add_u8(5, value, b'\x00')
}

///|
pub fn StepManeuverBuilder::finish(
  self : StepManeuverBuilder,
) -> @flatbuffers.Offset {
  self.fb.end_table()
}

///|
pub struct LaneBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn LaneBuilder::new(fb : @flatbuffers.Builder) -> LaneBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn LaneBuilder::add_indications(self : LaneBuilder, value : Offset) -> Unit {
  self.fb.add_offset(0, value)
}

///|
pub fn LaneBuilder::add_valid(self : LaneBuilder, value : Bool) -> Unit {
  self.fb.add_bool(1, value, false)
}

///|
pub fn LaneBuilder::finish(self : LaneBuilder) -> @flatbuffers.Offset {
  self.fb.end_table()
}

///|
pub struct IntersectionBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn IntersectionBuilder::new(
  fb : @flatbuffers.Builder,
) -> IntersectionBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn IntersectionBuilder::add_location(
  self : IntersectionBuilder,
  value : Position,
) -> Unit {
  self.fb.add_struct(0, position_bytes(value)[:], 4)
}

///|
pub fn IntersectionBuilder::add_bearings(
  self : IntersectionBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(1, value)
}

///|
pub fn IntersectionBuilder::add_classes(
  self : IntersectionBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(2, value)
}

///|
pub fn IntersectionBuilder::add_entry(
  self : IntersectionBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(3, value)
}

///|
pub fn IntersectionBuilder::add_in_bearing(
  self : IntersectionBuilder,
  value : UInt32,
) -> Unit {
  self.fb.add_u32(4, value, 0U)
}

///|
pub fn IntersectionBuilder::add_out_bearing(
  self : IntersectionBuilder,
  value : UInt32,
) -> Unit {
  self.fb.add_u32(5, value, 0U)
}

///|
pub fn IntersectionBuilder::add_lanes(
  self : IntersectionBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(6, value)
}

///|
pub fn IntersectionBuilder::finish(
  self : IntersectionBuilder,
) -> @flatbuffers.Offset {
  self.fb.end_table()
}

///|
pub struct StepBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn StepBuilder::new(fb : @flatbuffers.Builder) -> StepBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn StepBuilder::add_distance(self : StepBuilder, value : Float) -> Unit {
  self.fb.add_f32(0, value, 0.0)
}

///|
pub fn StepBuilder::add_duration(self : StepBuilder, value : Float) -> Unit {
  self.fb.add_f32(1, value, 0.0)
}

///|
pub fn StepBuilder::add_polyline(self : StepBuilder, value : Offset) -> Unit {
  self.fb.add_offset(2, value)
}

///|
pub fn StepBuilder::add_coordinates(self : StepBuilder, value : Offset) -> Unit {
  self.fb.add_offset(3, value)
}

///|
pub fn StepBuilder::add_weight(self : StepBuilder, value : Float) -> Unit {
  self.fb.add_f32(4, value, 0.0)
}

///|
pub fn StepBuilder::add_name(self : StepBuilder, value : Offset) -> Unit {
  self.fb.add_offset(5, value)
}

///|
pub fn StepBuilder::add_ref(self : StepBuilder, value : Offset) -> Unit {
  self.fb.add_offset(6, value)
}

///|
pub fn StepBuilder::add_pronunciation(
  self : StepBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(7, value)
}

///|
pub fn StepBuilder::add_destinations(
  self : StepBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(8, value)
}

///|
pub fn StepBuilder::add_exits(self : StepBuilder, value : Offset) -> Unit {
  self.fb.add_offset(9, value)
}

///|
pub fn StepBuilder::add_mode(self : StepBuilder, value : Offset) -> Unit {
  self.fb.add_offset(10, value)
}

///|
pub fn StepBuilder::add_maneuver(self : StepBuilder, value : Offset) -> Unit {
  self.fb.add_offset(11, value)
}

///|
pub fn StepBuilder::add_intersections(
  self : StepBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(12, value)
}

///|
pub fn StepBuilder::add_rotary_name(self : StepBuilder, value : Offset) -> Unit {
  self.fb.add_offset(13, value)
}

///|
pub fn StepBuilder::add_rotary_pronunciation(
  self : StepBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(14, value)
}

///|
pub fn StepBuilder::add_driving_side(self : StepBuilder, value : Bool) -> Unit {
  self.fb.add_bool(15, value, false)
}

///|
pub fn StepBuilder::finish(self : StepBuilder) -> @flatbuffers.Offset {
  self.fb.end_table()
}

///|
pub struct LegBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn LegBuilder::new(fb : @flatbuffers.Builder) -> LegBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn LegBuilder::add_distance(self : LegBuilder, value : Double) -> Unit {
  self.fb.add_f64(0, value, 0.0)
}

///|
pub fn LegBuilder::add_duration(self : LegBuilder, value : Double) -> Unit {
  self.fb.add_f64(1, value, 0.0)
}

///|
pub fn LegBuilder::add_weight(self : LegBuilder, value : Double) -> Unit {
  self.fb.add_f64(2, value, 0.0)
}

///|
pub fn LegBuilder::add_summary(self : LegBuilder, value : Offset) -> Unit {
  self.fb.add_offset(3, value)
}

///|
pub fn LegBuilder::add_annotations(self : LegBuilder, value : Offset) -> Unit {
  self.fb.add_offset(4, value)
}

///|
pub fn LegBuilder::add_steps(self : LegBuilder, value : Offset) -> Unit {
  self.fb.add_offset(5, value)
}

///|
pub fn LegBuilder::add_polyline(self : LegBuilder, value : Offset) -> Unit {
  self.fb.add_offset(6, value)
}

///|
pub fn LegBuilder::add_coordinates(self : LegBuilder, value : Offset) -> Unit {
  self.fb.add_offset(7, value)
}

///|
pub fn LegBuilder::finish(self : LegBuilder) -> @flatbuffers.Offset {
  self.fb.end_table()
}

///|
pub struct RouteObjectBuilder {
  fb : @flatbuffers.Builder
}

///|
pub fn RouteObjectBuilder::new(fb : @flatbuffers.Builder) -> RouteObjectBuilder {
  fb.start_table()
  { fb, }
}

///|
pub fn RouteObjectBuilder::add_distance(
  self : RouteObjectBuilder,
  value : Float,
) -> Unit {
  self.fb.add_f32(0, value, 0.0)
}

///|
pub fn RouteObjectBuilder::add_duration(
  self : RouteObjectBuilder,
  value : Float,
) -> Unit {
  self.fb.add_f32(1, value, 0.0)
}

///|
pub fn RouteObjectBuilder::add_weight(
  self : RouteObjectBuilder,
  value : Float,
) -> Unit {
  self.fb.add_f32(2, value, 0.0)
}

///|
pub fn RouteObjectBuilder::add_weight_name(
  self : RouteObjectBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(3, value)
}

///|
pub fn RouteObjectBuilder::add_confidence(
  self : RouteObjectBuilder,
  value : Float,
) -> Unit {
  self.fb.add_f32(4, value, 0.0)
}

///|
pub fn RouteObjectBuilder::add_polyline(
  self : RouteObjectBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(5, value)
}

///|
pub fn RouteObjectBuilder::add_coordinates(
  self : RouteObjectBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(6, value)
}

///|
pub fn RouteObjectBuilder::add_legs(
  self : RouteObjectBuilder,
  value : Offset,
) -> Unit {
  self.fb.add_offset(7, value)
}

///|
pub fn RouteObjectBuilder::finish(
  self : RouteObjectBuilder,
) -> @flatbuffers.Offset {
  self.fb.end_table()
}
