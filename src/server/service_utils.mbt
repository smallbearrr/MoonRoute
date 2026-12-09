// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/service/utils.hpp

///|
pub const PARAMETER_SIZE_MISMATCH_MSG = "Number of elements in {} size {} does not match coordinate size {}"

///|
pub fn[T] constrainParamSize(
  msg_template : String,
  name : String,
  param : ArrayView[T],
  target_size : Int32,
  help : @ref.Ref[String],
) -> Bool {
  let size = param.length()
  if size > 0 && size != target_size {
    help.val = format_parameter_size_message(
      msg_template, name, size, target_size,
    )
    true
  } else {
    false
  }
}

///|
fn format_parameter_size_message(
  template : String,
  name : String,
  size : Int32,
  target_size : Int32,
) -> String {
  let parts = template.split("{}").map(part => part.to_owned()).to_array()
  if parts.length() != 4 {
    template
  } else {
    parts[0] +
    name +
    parts[1] +
    size.to_string() +
    parts[2] +
    target_size.to_string() +
    parts[3]
  }
}
