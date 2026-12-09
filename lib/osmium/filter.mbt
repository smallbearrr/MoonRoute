// MoonRoute infrastructure, no OSRM source.

///|
pub struct TagMatcher {
  priv key : String
  priv value : String?
}

///|
pub fn TagMatcher::key(key : String) -> TagMatcher {
  TagMatcher::{ key, value: None, }
}

///|
pub fn TagMatcher::key_value(key : String, value : String) -> TagMatcher {
  TagMatcher::{ key, value: Some(value), }
}

///|
pub(open) trait TagFilter {
  fn matches(Self, Tag) -> Bool
}

///|
pub struct TagsFilter {
  priv default_result : Bool
  priv rules : Array[(Bool, TagMatcher)]
}

///|
pub fn TagsFilter::new(default_result : Bool) -> TagsFilter {
  TagsFilter::{ default_result, rules: [], }
}

///|
pub fn TagsFilter::add_rule(
  self : TagsFilter,
  result : Bool,
  matcher : TagMatcher,
) -> Unit {
  self.rules.push((result, matcher))
}

///|
pub impl TagFilter for TagsFilter with fn matches(self, tag) {
  for rule in self.rules {
    if rule.1.key == tag.key &&
      (rule.1.value is None || rule.1.value == Some(tag.value)) {
      return rule.0
    }
  }
  self.default_result
}

///|
pub struct KeyFilter {
  priv default_result : Bool
  priv rules : Array[(Bool, String)]
}

///|
pub fn KeyFilter::new(default_result : Bool) -> KeyFilter {
  KeyFilter::{ default_result, rules: [], }
}

///|
pub fn KeyFilter::add(self : KeyFilter, result : Bool, key : String) -> Unit {
  self.rules.push((result, key))
}

///|
pub impl TagFilter for KeyFilter with fn matches(self, tag) {
  for rule in self.rules {
    if tag.key == rule.1 {
      return rule.0
    }
  }
  self.default_result
}

///|
pub fn KeyFilter::filter_tags(self : KeyFilter, tags : TagList) -> Array[Tag] {
  let result = []
  for tag in tags.iter() {
    if TagFilter::matches(self, tag) {
      result.push(tag)
    }
  }
  result
}

///|
pub struct KeyValueFilter {
  priv default_result : Bool
  priv rules : Array[(Bool, String, String)]
}

///|
pub fn KeyValueFilter::new(default_result : Bool) -> KeyValueFilter {
  KeyValueFilter::{ default_result, rules: [], }
}

///|
pub fn KeyValueFilter::add(
  self : KeyValueFilter,
  result : Bool,
  key : String,
  value : String,
) -> Unit {
  self.rules.push((result, key, value))
}

///|
pub impl TagFilter for KeyValueFilter with fn matches(self, tag) {
  for rule in self.rules {
    if tag.key == rule.1 && tag.value == rule.2 {
      return rule.0
    }
  }
  self.default_result
}

///|
pub fn[F : TagFilter] match_any_of(tags : TagList, filter : F) -> Bool {
  for tag in tags.iter() {
    if TagFilter::matches(filter, tag) {
      return true
    }
  }
  false
}

///|
pub fn[F : TagFilter] match_none_of(tags : TagList, filter : F) -> Bool {
  !match_any_of(tags, filter)
}

///|
pub extend TagsFilter with TagFilter::{matches}

///|
pub extend KeyFilter with TagFilter::{matches}

///|
pub extend KeyValueFilter with TagFilter::{matches}
