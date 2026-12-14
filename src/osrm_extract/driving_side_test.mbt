// MoonRoute infrastructure, no OSRM source.

///|
let london_junction : String =
  #|<node id="1" lon="-0.127600" lat="51.507200"/>
  #|<node id="2" lon="-0.124720" lat="51.507200"/>
  #|<node id="3" lon="-0.121840" lat="51.507200"/>
  #|<node id="4" lon="-0.124720" lat="51.505402"/>
  #|<way id="5"><nd ref="1"/><nd ref="2"/><tag k="highway" v="primary"/><tag k="name" v="west"/></way>
  #|<way id="6"><nd ref="2"/><nd ref="3"/><tag k="highway" v="primary"/><tag k="name" v="east"/></way>
  #|<way id="7"><nd ref="2"/><nd ref="4"/><tag k="highway" v="primary"/><tag k="name" v="south"/></way>

///|
let shenzhen_river_nodes : String =
  #|<node id="1" lon="114.020000" lat="22.506600"/>
  #|<node id="2" lon="114.029720" lat="22.506600"/>
  #|<node id="3" lon="114.020000" lat="22.497570"/>
  #|<node id="4" lon="114.029720" lat="22.497570"/>

///|
async fn extract_driving_side_fixture(
  dir : String,
  fixture : String,
  mode~ : String = "on",
) -> String {
  let input = dir + "/input.osm"
  let config = @extractor_main.ExtractorConfig::new()
  config.input_path = input
  config.profile_path = "profiles/car.lua"
  config.driving_side_index = mode
  config.use_default_output_names(input)
  @fs.write_text(
    input,
    "<osm version=\"0.6\" generator=\"fixture\">\n" + fixture + "\n</osm>",
  )
  @osrm_extract.extract(config)
  config.get_path("")
}

///|
fn assert_driving_sides(
  output : String,
  expected : Map[String, Bool],
) -> Unit raise {
  let data = @model.read_node_data(output + ".osrm.ebg_nodes")
  let names = @model.read_names(output + ".osrm.names")
  let seen : Map[String, Bool] = {}
  for id in 0U..<data.number_of_nodes() {
    let name = names.get_name_for_id(data.get_name_id(id))
    let side = data.is_left_hand_driving(id)
    assert_eq(Some(side), expected.get(name), msg="Driving side for \{name}")
    seen[name] = side
  }
  assert_eq(seen.length(), expected.length())
}

///|
fn junction_turn_times(output : String) -> (Double, Double) raise {
  let (_, ids) = @model.read_nodes(output + ".osrm.nbg_nodes")
  let indices : Array[@ebg.TurnIndexBlock] = @model.read_turn_penalties_index(
    output + ".osrm.turn_penalties_index",
  )
  let (_, edges, _) = @model.read_edge_based_graph(output + ".osrm.ebg")
  let (_, durations) = @model.read_edge_based_node_weights_durations(
    output + ".osrm.enw",
  )
  let mut west = None
  let mut east = None
  for edge in edges {
    let turn = indices[edge.data.turn_id.reinterpret_as_int()]
    if ids[turn.from_id.reinterpret_as_int()].value() == 4UL &&
      ids[turn.via_id.reinterpret_as_int()].value() == 2UL {
      // The edge includes the incoming segment and the turn penalty.
      let time = (edge.data.duration.value() +
        durations[edge.target.reinterpret_as_int()].value()).to_double() /
        10.0
      match ids[turn.to_id.reinterpret_as_int()].value() {
        1UL => west = Some(time)
        3UL => east = Some(time)
        _ => ()
      }
    }
  }
  guard (west, east) is (Some(west), Some(east)) else {
    fail("Both turns from the south must be present")
  }
  (west, east)
}

///|
async test "coordinate driving side reaches the extracted graph and changes oncoming turn costs" {
  let dir = "src/osrm_extract/testdata/.junction-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let london = extract_driving_side_fixture(dir, london_junction)
  assert_driving_sides(london, { "west": true, "east": true, "south": true })
  let (left_west, left_east) = junction_turn_times(london)
  assert_true((left_west - 24.0).abs() <= 1.0, msg="West turn: \{left_west}s")
  assert_true((left_east - 29.5).abs() <= 1.0, msg="East turn: \{left_east}s")

  let right = extract_driving_side_fixture(dir, london_junction, mode="off")
  assert_driving_sides(right, { "west": false, "east": false, "south": false })
  let (right_west, right_east) = junction_turn_times(right)
  assert_true(right_west > left_west)
  assert_true(right_east < left_east)

  let auto = extract_driving_side_fixture(dir, london_junction, mode="auto")
  assert_driving_sides(auto, { "west": true, "east": true, "south": true })
  assert_eq(junction_turn_times(auto), (left_west, left_east))
}

///|
async test "mixed extract keeps both driving sides in on and auto modes" {
  let dir = "src/osrm_extract/testdata/.mixed-sides-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let fixture = shenzhen_river_nodes +
    (
      #|
      #|<way id="5"><nd ref="1"/><nd ref="2"/><tag k="highway" v="primary"/><tag k="name" v="north"/></way>
      #|<way id="6"><nd ref="3"/><nd ref="4"/><tag k="highway" v="primary"/><tag k="name" v="south"/></way>
    )
  for mode in ["on", "auto"] {
    let output = extract_driving_side_fixture(dir, fixture, mode~)
    assert_driving_sides(output, { "north": false, "south": true })
  }
}

///|
async test "the last node determines the side of a way crossing the boundary" {
  let dir = "src/osrm_extract/testdata/.crossing-\{@sys.shm_process_id()}"
  @fs.mkdir(dir)
  defer @fs.remove(dir, recursive=true)
  let fixture = shenzhen_river_nodes +
    (
      #|
      #|<way id="5"><nd ref="1"/><nd ref="3"/><tag k="highway" v="primary"/><tag k="name" v="crossing"/></way>
    )
  let output = extract_driving_side_fixture(dir, fixture)
  assert_driving_sides(output, { "crossing": true })
}
