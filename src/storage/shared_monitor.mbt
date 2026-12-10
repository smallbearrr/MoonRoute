// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/storage/shared_monitor.hpp

///|
pub(open) trait SharedMonitorData {
  fn name() -> String
  fn size() -> Int32
  fn alignment() -> Int32
  fn from_bytes(BytesView) -> Self
  fn to_bytes(Self) -> Bytes
}

///|
priv struct MonitorMapping {
  mut address : Int64
  length : Int64
}

///|
fn MonitorMapping::address(self : MonitorMapping) -> Int64 raise {
  if self.address == 0L {
    raise @base.exception("shared monitor is closed")
  }
  self.address
}

///|
pub struct SharedDataView {
  priv mapping : MonitorMapping
  priv offset : Int32
  priv size : Int32
}

///|
pub fn SharedDataView::size(self : SharedDataView) -> Int32 {
  self.size
}

///|
pub fn SharedDataView::read(self : SharedDataView) -> Bytes raise {
  let result = Bytes::make(self.size, b'\x00')
  @sys.shm_read(self.mapping.address(), self.offset, result, self.size)
  result
}

///|
pub fn SharedDataView::write(
  self : SharedDataView,
  bytes : Bytes,
) -> Unit raise {
  if bytes.length() != self.size {
    raise @base.exception("shared data has an unexpected size")
  }
  @sys.shm_write(self.mapping.address(), self.offset, bytes, self.size)
}

///|
pub struct MutexType {
  priv mapping : MonitorMapping
}

///|
pub fn MutexType::lock(self : MutexType) -> Unit raise {
  @sys.shm_mutex_lock(self.mapping.address())
}

///|
pub fn MutexType::unlock(self : MutexType) -> Unit raise {
  @sys.shm_mutex_unlock(self.mapping.address())
}

///|
priv struct InvertedLock {
  lock : MutexType
  mut active : Bool
}

///|
fn InvertedLock::new(lock : MutexType) -> InvertedLock raise {
  lock.unlock()
  { lock, active: true, }
}

///|
fn InvertedLock::restore(self : InvertedLock) -> Unit raise {
  if self.active {
    self.lock.lock()
    self.active = false
  }
}

///|
/// Identifies a shared monitor before its segment is opened.
pub struct SharedMonitorName[D] {
  priv marker : D?
}

///|
pub struct SharedMonitor[D] {
  priv name : SharedMonitorName[D]
  priv view : SharedDataView
}

///|
fn segment_name(name : String) -> String {
  if name.has_prefix("/") {
    name
  } else {
    "/" + name
  }
}

///|
fn data_offset(alignment : Int32) -> Int32 raise {
  if alignment <= 0 || (alignment & (alignment - 1)) != 0 {
    raise @base.exception("invalid shared data alignment")
  }
  let internal_size = @sys.shm_sync_size().to_int64()
  let alignment = alignment.to_int64()
  let offset = (internal_size + alignment - 1L) / alignment * alignment
  offset.to_int()
}

///|
/// Obtain a typed name for checking or removing a segment before opening it.
pub fn[D] SharedMonitor::named() -> SharedMonitorName[D] {
  { marker: None, }
}

///|
pub fn[D : SharedMonitorData] SharedMonitorName::exists(
  _self : SharedMonitorName[D],
) -> Bool {
  let descriptor = @sys.shm_open(segment_name(D::name()), read_only=true) catch {
    _ => return false
  }
  @sys.fileio_close(descriptor) catch {
    _ => ()
  }
  true
}

///|
pub fn[D : SharedMonitorData] SharedMonitorName::remove(
  _self : SharedMonitorName[D],
) -> Unit {
  @sys.shm_unlink(segment_name(D::name())) catch {
    _ => ()
  }
}

///|
fn[D : SharedMonitorData] SharedMonitor::map(
  name : SharedMonitorName[D],
  initial : D?,
) -> SharedMonitor[D] raise {
  let size = D::size()
  if size <= 0 {
    raise @base.exception("invalid shared data size")
  }
  let offset = data_offset(D::alignment())
  let length = offset.to_int64() + size.to_int64()
  let segment = segment_name(D::name())
  let descriptor = @sys.shm_open(segment, create=initial is Some(_))
  defer (@sys.fileio_close(descriptor) catch { _ => () })
  // Serialize initialization and mapping across processes. Closing the
  // descriptor releases this lock without affecting the mapping.
  @sys.shm_lock_file(descriptor)
  let (actual, _) = @sys.fstat_descriptor(descriptor)
  let initialize = actual == 0L && initial is Some(_)
  if initialize {
    @sys.shm_resize(descriptor, length)
  } else if actual != length {
    raise @base.exception(
      "Wrong shared memory block '\{segment}' size \{actual}, expected \{length} bytes",
    )
  }
  errdefer (if initialize {
    @sys.shm_resize(descriptor, 0L) catch {
      _ => ()
    }
    @sys.shm_unlink(segment) catch {
      _ => ()
    }
  })
  let address = @sys.shm_map(descriptor, length)
  errdefer (@sys.shm_unmap(address, length) catch { _ => () })
  let mapping = { address, length, }
  let view = { mapping, offset, size, }
  if initialize && initial is Some(value) {
    @sys.shm_mutex_init(address)
    @sys.shm_cond_init(address + @sys.shm_cond_offset().to_int64())
    view.write(D::to_bytes(value))
  }
  { name, view, }
}

///|
pub fn[D : SharedMonitorData] SharedMonitor::new(
  initial_data : D,
) -> SharedMonitor[D] raise {
  let name : SharedMonitorName[D] = SharedMonitor::named()
  SharedMonitor::map(name, Some(initial_data))
}

///|
pub fn[D : SharedMonitorData] SharedMonitor::open() -> SharedMonitor[D] raise {
  let name : SharedMonitorName[D] = SharedMonitor::named()
  SharedMonitor::map(name, None)
}

///|
pub fn[D] SharedMonitor::data(self : SharedMonitor[D]) -> SharedDataView {
  self.view
}

///|
pub fn[D : SharedMonitorData] SharedMonitor::read_data(
  self : SharedMonitor[D],
) -> D raise {
  D::from_bytes(self.data().read())
}

///|
pub fn[D : SharedMonitorData] SharedMonitor::write_data(
  self : SharedMonitor[D],
  value : D,
) -> Unit raise {
  self.data().write(D::to_bytes(value))
}

///|
pub fn[D] SharedMonitor::get_mutex(self : SharedMonitor[D]) -> MutexType {
  { mapping: self.view.mapping, }
}

///|
/// Wait with the monitor mutex held. The mutex is held again on return.
pub fn[D] SharedMonitor::wait(
  self : SharedMonitor[D],
  lock : MutexType,
) -> Unit raise {
  let mapping = self.view.mapping
  if mapping.address() != lock.mapping.address() {
    raise @base.exception("wait requires the monitor's mutex")
  }
  let address = mapping.address()
  @sys.shm_cond_wait(address + @sys.shm_cond_offset().to_int64(), address)
}

///|
pub fn[D] SharedMonitor::notify_all(self : SharedMonitor[D]) -> Unit raise {
  let address = self.view.mapping.address()
  @sys.shm_cond_broadcast(address + @sys.shm_cond_offset().to_int64())
}

///|
pub fn[D] SharedMonitor::close(self : SharedMonitor[D]) -> Unit raise {
  let mapping = self.view.mapping
  if mapping.address != 0L {
    @sys.shm_unmap(mapping.address, mapping.length)
    mapping.address = 0L
  }
}

///|
pub fn[D : SharedMonitorData] SharedMonitor::remove(
  self : SharedMonitor[D],
) -> Unit {
  self.name.remove()
}

///|
pub fn[D : SharedMonitorData] SharedMonitor::exists(
  self : SharedMonitor[D],
) -> Bool {
  self.name.exists()
}
