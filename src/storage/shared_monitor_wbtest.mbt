// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/shared_monitor.hpp

///|
struct MonitorTestData {
  bytes : Bytes
}

///|
pub impl SharedMonitorData for MonitorTestData with fn name() {
  "/moonroute_shared_monitor_test_" + @sys.shm_process_id().to_string()
}

///|
pub impl SharedMonitorData for MonitorTestData with fn size() {
  16
}

///|
pub impl SharedMonitorData for MonitorTestData with fn alignment() {
  8
}

///|
pub impl SharedMonitorData for MonitorTestData with fn from_bytes(bytes) {
  MonitorTestData::{ bytes: bytes.to_owned(), }
}

///|
pub impl SharedMonitorData for MonitorTestData with fn to_bytes(self) {
  self.bytes
}

///|
test "shared_monitor/data_does_not_overlap_synchronization" {
  let monitor = SharedMonitor::new({ bytes: Bytes::make(16, 7), }) catch {
    @base.Exception::Exception(message) => fail(message)
    _ => fail("monitor creation failed")
  }
  defer {
    monitor.close() catch {
      _ => ()
    }
    monitor.remove() catch {
      _ => ()
    }
  }
  let view = monitor.data()
  view.write(Bytes::make(16, 23)) catch {
    @base.Exception::Exception(message) => fail(message)
    _ => fail("data write failed")
  }
  let lock = monitor.get_mutex()
  lock.lock() catch {
    @base.Exception::Exception(message) => fail(message)
    _ => fail("mutex lock failed")
  }
  monitor.notify_all() catch {
    @base.Exception::Exception(message) => fail(message)
    _ => fail("condition broadcast failed")
  }
  lock.unlock() catch {
    @base.Exception::Exception(message) => fail(message)
    _ => fail("mutex unlock failed")
  }
  assert_eq(view.read().length(), 16)
  assert_true(monitor.exists())
}
