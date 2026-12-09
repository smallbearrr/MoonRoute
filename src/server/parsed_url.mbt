// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/parsed_url.hpp

///|
pub(all) struct ParsedURL {
  service : String
  version : UInt32
  profile : String
  query : String
  prefix_length : Int32
}
