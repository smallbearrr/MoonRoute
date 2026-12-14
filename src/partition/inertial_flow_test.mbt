// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/inertial_flow.hpp, src/partitioner/inertial_flow.cpp

///|
test "inertial flow preserves the integer weight of the retained cut" {
  let positions = [
    (7, 3),
    (0, 7),
    (1, 2),
    (2, 4),
    (3, 5),
    (4, 6),
    (5, 0),
    (6, 1),
  ]
  let coordinates = positions.map(position => {
    let (lon, lat) = position
    @geo.Coordinate::new(@geo.FixedLongitude(lon), @geo.FixedLatitude(lat))
  })
  let adjacency : Array[Array[UInt32]] = [
    [1, 2, 3, 4, 5],
    [0, 2, 3],
    [0, 1, 3, 6],
    [0, 1, 2, 6],
    [0],
    [0],
    [2, 3],
    [],
  ]
  let edges : Array[@partition.BisectionInputEdge] = []
  for source, targets in adjacency {
    for target in targets {
      edges.push(
        @partition.GraphConstructionWrapper::new(
          source.reinterpret_as_uint(),
          @partition.BisectionEdge::new(target~),
        ),
      )
    }
  }
  let graph = @partition.make_bisection_graph(coordinates, edges)
  let view = @partition.BisectionGraphView::new(graph)

  // The first cut has raw score 3 * (5 / 4.5), retained as 3 * 1.
  // The second cut's score of 2 * (7 / 4.5) falls between those scores.
  let cut = @partition.compute_inertial_flow_cut(view, 2, 1.125, 0.125)
  assert_eq(cut.num_edges, 3)
  assert_eq(cut.num_nodes_source, 3)
  assert_eq(cut.flags, [true, false, false, false, true, true, false, false])
  for workers in [2, 8] {
    let parallel_cut = @partition.compute_inertial_flow_cut(
      view,
      2,
      1.125,
      0.125,
      workers~,
    )
    assert_eq(parallel_cut.num_edges, cut.num_edges)
    assert_eq(parallel_cut.num_nodes_source, cut.num_nodes_source)
    assert_eq(parallel_cut.flags, cut.flags)
  }

  let looser_cut = @partition.compute_inertial_flow_cut(view, 2, 1.75, 0.125)
  assert_eq(looser_cut.num_edges, 2)
  assert_eq(looser_cut.num_nodes_source, 1)
  assert_eq(looser_cut.flags, [
    false, false, false, false, false, false, true, false,
  ])
}
