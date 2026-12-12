// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/engine.hpp

///|
test "engine cleanup is callable through the public interface" {
  let _ : (@engine_main.Engine) -> Unit raise = engine => {
    let interface : &@engine_main.EngineInterface = engine
    interface.close()
  }
}
