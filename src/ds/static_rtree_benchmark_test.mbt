// MoonRoute infrastructure, no OSRM source.

///|
fn static_rtree_benchmark_sample(
  tree : @ds.StaticRTree[RTreeTestData],
) -> (Double, UInt64) {
  let start = @bench.monotonic_clock_start()
  let mut fingerprint = 14695981039346656037UL
  for index in 0..<8192 {
    let query = @geo.Coordinate::new(
      @geo.FixedLongitude(index % 128 * 1_000_000 + 500_000),
      @geo.FixedLatitude(800_000),
    )
    tree.nearest_with_filter_visit(
      query,
      _ => (true, true),
      (count, _) => count >= 8,
      candidate => {
        fingerprint = (fingerprint ^ candidate.data.u.to_uint64()) *
          1099511628211UL
      },
    )
  }
  (@bench.monotonic_clock_end(start) / 8192.0, fingerprint)
}

///|
test "static rtree nearest reusable queue benchmark" {
  let coordinates = Array::make(
    129,
    @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(0)),
  )
  for index in 0..<coordinates.length() {
    coordinates[index] = @geo.Coordinate::new(
      @geo.FixedLongitude(index * 1_000_000),
      @geo.FixedLatitude(index % 11 * 100_000),
    )
  }
  let edges = Array::make(128, RTreeTestData::{
    u: 0U,
    v: 1U,
    forward: true,
    reverse: true,
  })
  for index in 0..<edges.length() {
    edges[index] = {
      ..edges[index],
      u: index.to_uint(),
      v: (index + 1).to_uint(),
    }
  }
  let tree = @ds.StaticRTree::new(edges, @base.VectorView::new(coordinates))
  let reusable_queue_samples : Array[Double] = []
  let mut expected_fingerprint = 0UL
  for _ in 0..<5 {
    let (reusable_queue_time, reusable_fingerprint) = static_rtree_benchmark_sample(
      tree,
    )
    reusable_queue_samples.push(reusable_queue_time)
    if expected_fingerprint == 0UL {
      expected_fingerprint = reusable_fingerprint
    } else {
      assert_eq(reusable_fingerprint, expected_fingerprint)
    }
  }
  reusable_queue_samples.sort()
  println(
    "nearest R-tree reusable queue median: \{reusable_queue_samples[2]} us/request; fingerprint \{expected_fingerprint}",
  )
}
