// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/api/table_api.hpp

///|
test "table exposes base JSON waypoint generation" {
  // Type-check the call from outside the package without a data facade fixture.
  ignore(fn(
    table : @engine_api.TableAPI,
    candidates : ArrayView[@engine_types.PhantomNodeCandidates],
  ) -> @json.JsonArray raise {
    table.as_base().make_waypoints(candidates)
  })
}
