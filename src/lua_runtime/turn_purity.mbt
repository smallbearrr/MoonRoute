// MoonRoute infrastructure, no OSRM source.

///|
pub impl @profile_api.ScriptingEnvironment for Sol2ScriptingEnvironment with fn turn_processing_is_pure(
  self,
) {
  // The audited profile and its modules only read setup values and query
  // the obstacle map for this turn. The minor-road helper reads turn legs,
  // and the callback writes only this turn's weight and duration.
  // Without a callable turn callback, the host uses just the turn and properties.
  match self.context {
    Some(context) =>
      !context.has_turn_penalty_function || context.checked_car_profile
    None => false
  }
}
