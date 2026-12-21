// MoonRoute infrastructure, no OSRM source.

///|
test "MLD indexed endpoint worker scaling" {
  let facade = mld_table_test_facade(ring_size=1000)
  let candidates = Array::makei(100, i => {
    [ring_phantom((i * 10).reinterpret_as_uint())]
  })
  let all = Array::makei(100, i => i)
  let output = @sys.ForkJoinBuffer::new(12, 16)
  defer output.close()
  for workers in [1, 12] {
    for (sources, targets) in [(all, all), ([0], all), (all, [0])] {
      for use_index in [false, true] {
        let wall_samples = []
        let medians = []
        let mut peak_rss = 0L
        for _ in 0..<3 {
          let wall_start = @bench.monotonic_clock_start()
          @sys.fork_join(workers, output, workers~, (start, end, buffer) => {
            for worker in start..<end {
              let engine = @engine_types.MLDSearchEngineData::new()
              let expected = many_to_many_search_mld(
                engine, facade, candidates, sources, targets, true,
              )
              let mut elapsed = 0.0
              for _ in 0..<5 {
                let query_start = @bench.monotonic_clock_start()
                let result = search_mld_table(
                  engine,
                  facade,
                  candidates,
                  sources,
                  targets,
                  true,
                  (),
                  use_index~,
                )
                elapsed += @bench.monotonic_clock_end(query_start)
                assert_true(result.0 == expected.0 && result.1 == expected.1)
              }
              buffer.set_double(worker, elapsed / 5.0)
              buffer.set_int64(
                worker,
                @sys.peak_resident_memory_bytes()
                .unwrap_or(0UL)
                .reinterpret_as_int64(),
                offset=8,
              )
            }
          })
          wall_samples.push(@bench.monotonic_clock_end(wall_start))
          let worker_samples = Array::makei(workers, worker => {
            peak_rss = peak_rss.max(output.get_int64(worker, offset=8))
            output.get_double(worker)
          })
          worker_samples.sort()
          medians.push(worker_samples[workers / 2])
        }
        wall_samples.sort()
        medians.sort()
        println(
          "MLD ring workers=\{workers} \{sources.length()}x\{targets.length()} use_index=\{use_index} worker_us=\{medians[0]},\{medians[1]},\{medians[2]} wall_us=\{wall_samples[0]},\{wall_samples[1]},\{wall_samples[2]} peak_rss_bytes=\{peak_rss}",
        )
      }
    }
  }
}
