// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/conditional_restrictions.hpp, src/util/conditional_restrictions.cpp

///|
#derive(Eq, Debug)
pub(all) struct ConditionalRestriction {
  value : String
  condition : String
}

///|
fn split_conditional_restrictions(input : String) -> Array[String] {
  let parts : Array[String] = []
  let mut depth = 0
  let mut start = 0
  for index in 0..<input.length() {
    match input.get_char(index) {
      Some('(') => depth += 1
      Some(')') => depth -= 1
      Some(';') if depth == 0 => {
        parts.push(input[start:index].to_owned())
        start = index + 1
      }
      _ => ()
    }
  }
  parts.push(input[start:].to_owned())
  parts
}

///|
pub fn parse_conditional_restrictions(
  input : String,
) -> Array[ConditionalRestriction] {
  let parts = split_conditional_restrictions(input)
  let result : Array[ConditionalRestriction] = []
  for raw in parts {
    let item = raw.trim()
    let mut at = None
    for index in 0..<item.length() {
      if item.get_char(index) == Some('@') {
        at = Some(index)
        break
      }
    }
    match at {
      Some(index) => {
        if index == 0 || index + 1 >= item.length() {
          return []
        }
        let value = item[0:index].trim().to_owned()
        let condition = item[index + 1:].trim()
        let condition = if condition.has_prefix("(") &&
          condition.has_suffix(")") {
          condition[1:condition.length() - 1].trim().to_owned()
        } else {
          condition.to_owned()
        }
        if value == "" || condition == "" {
          return []
        }
        result.push({ value, condition, })
      }
      None => return []
    }
  }
  result
}
