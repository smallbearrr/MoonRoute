// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/parsing_toolkit.hpp

///|
test "apply access tokens ignores leading empty selected lane for separator" {
  assert_eq(@model.applyAccessTokens("|x", "yes|yes"), "x")
}
