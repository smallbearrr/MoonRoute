// MoonRoute infrastructure, no OSRM source.

///|
#derive(Eq, Debug)
pub(all) enum ErrorKind {
  UnknownOption
  AmbiguousOption
  MissingArgument
  UnexpectedArgument
  InvalidValue
  MultipleOccurrences
  MultipleValues
  AtLeastOneValue
  TooManyPositional
  RequiredOption
  ExplicitValueExpected
}

///|
pub suberror CliError {
  CliError(ErrorKind, String, String, String)
}

///|
pub fn CliError::to_string(self : CliError) -> String {
  match self {
    CliError(_, _, _, message) => message
  }
}

///|
#derive(Debug, Eq)
pub(all) enum Value {
  Str(String)
  Int(Int64)
  UInt(UInt64)
  Double(Double)
  Bool(Bool)
  List(Array[Value])
}

///|
pub fn Value::as_string(self : Value) -> String {
  match self {
    Str(value) => value
    _ => abort("value is not a string")
  }
}

///|
pub fn Value::as_int(self : Value) -> Int64 {
  match self {
    Int(value) => value
    _ => abort("value is not an integer")
  }
}

///|
pub fn Value::as_uint(self : Value) -> UInt64 {
  match self {
    UInt(value) => value
    _ => abort("value is not an unsigned integer")
  }
}

///|
pub fn Value::as_double(self : Value) -> Double {
  match self {
    Double(value) => value
    _ => abort("value is not a double")
  }
}

///|
pub fn Value::as_bool(self : Value) -> Bool {
  match self {
    Bool(value) => value
    _ => abort("value is not a boolean")
  }
}

///|
pub fn Value::as_list(self : Value) -> Array[Value] {
  match self {
    List(value) => value
    _ => abort("value is not a list")
  }
}

///|
pub(all) suberror InvalidArgument {
  InvalidArgument
}

///|
struct ValueSpec {
  kind : String
  default : Value?
  default_display : String?
  implicit : Value?
  element : ValueSpec?
  enum_values : Array[String]
  converter : ((String) -> Value raise)?
  is_switch : Bool
  multitoken_values : Bool
  required_value : Bool
}

///|
fn make_spec(kind : String) -> ValueSpec {
  {
    kind,
    default: None,
    default_display: None,
    implicit: None,
    element: None,
    enum_values: [],
    converter: None,
    is_switch: false,
    multitoken_values: false,
    required_value: false,
  }
}

///|
pub fn ValueSpec::string() -> ValueSpec {
  make_spec("string")
}

///|
pub fn ValueSpec::int() -> ValueSpec {
  make_spec("int")
}

///|
pub fn ValueSpec::uint() -> ValueSpec {
  make_spec("uint")
}

///|
pub fn ValueSpec::int64() -> ValueSpec {
  make_spec("int64")
}

///|
pub fn ValueSpec::short() -> ValueSpec {
  make_spec("short")
}

///|
pub fn ValueSpec::uint64() -> ValueSpec {
  make_spec("uint64")
}

///|
pub fn ValueSpec::double() -> ValueSpec {
  make_spec("double")
}

///|
pub fn ValueSpec::bool() -> ValueSpec {
  make_spec("bool")
}

///|
pub fn ValueSpec::bool_switch() -> ValueSpec {
  { ..make_spec("bool"), is_switch: true, default: Some(Bool(false)), }
}

///|
pub fn ValueSpec::path() -> ValueSpec {
  make_spec("path")
}

///|
pub fn ValueSpec::list_of(element : ValueSpec) -> ValueSpec {
  { ..make_spec("list"), element: Some(element), }
}

///|
pub fn ValueSpec::enum_value(values : Array[String]) -> ValueSpec {
  { ..make_spec("enum"), enum_values: values, }
}

///|
pub fn invalid_argument() -> Unit raise InvalidArgument {
  raise InvalidArgument
}

///|
pub fn ValueSpec::custom(convert : (String) -> Value raise) -> ValueSpec {
  { ..make_spec("custom"), converter: Some(convert), }
}

///|
pub fn ValueSpec::double_with_unlimited(replace : Double) -> ValueSpec {
  {
    ..make_spec("double_unlimited"),
    converter: Some(fn(text) raise {
      if text.to_lower() == "unlimited" {
        Double(replace)
      } else {
        parse_double(text)
      }
    }),
  }
}

///|
pub fn ValueSpec::default_value(
  self : ValueSpec,
  value : Value,
  display? : String,
) -> ValueSpec {
  { ..self, default: Some(value), default_display: display, }
}

///|
pub fn ValueSpec::implicit_value(self : ValueSpec, value : Value) -> ValueSpec {
  { ..self, implicit: Some(value), }
}

///|
pub fn ValueSpec::composing(self : ValueSpec) -> ValueSpec {
  // The command line is the only source of values.
  self
}

///|
pub fn ValueSpec::multitoken(self : ValueSpec) -> ValueSpec {
  { ..self, multitoken_values: true, }
}

///|
pub fn ValueSpec::required(self : ValueSpec) -> ValueSpec {
  { ..self, required_value: true, }
}

///|
priv struct OptionEntry {
  name : String
  long_name : String?
  short_name : String?
  spec : ValueSpec?
  description : String
}

///|
priv struct OptionGroup {
  caption : String
  entries : Array[OptionEntry]
}

///|
pub struct OptionsDescription {
  priv caption : String
  priv entries : Array[OptionEntry]
  priv groups : Array[OptionGroup]
}

///|
pub fn OptionsDescription::new(caption? : String) -> OptionsDescription {
  { caption: caption.unwrap_or(""), entries: [], groups: [], }
}

///|
fn split_option_name(name : String) -> (String?, String?) {
  match name.split_once(",") {
    Some((long, short)) =>
      (Some(long.to_owned()), Some(short.trim().to_owned()))
    None =>
      if name.length() == 1 {
        (None, Some(name))
      } else {
        (Some(name), None)
      }
  }
}

///|
fn add_entry(
  self : OptionsDescription,
  entry : OptionEntry,
) -> OptionsDescription {
  self.entries.push(entry)
  self
}

///|
pub fn OptionsDescription::add_flag(
  self : OptionsDescription,
  name : String,
  description : String,
) -> OptionsDescription {
  let (long_name, short_name) = split_option_name(name)
  add_entry(self, { name, long_name, short_name, spec: None, description, })
}

///|
pub fn OptionsDescription::add_option(
  self : OptionsDescription,
  name : String,
  spec : ValueSpec,
  description : String,
) -> OptionsDescription {
  let (long_name, short_name) = split_option_name(name)
  add_entry(self, {
    name,
    long_name,
    short_name,
    spec: Some(spec),
    description,
  })
}

///|
pub fn OptionsDescription::add_group(
  self : OptionsDescription,
  group : OptionsDescription,
) -> OptionsDescription {
  if group.caption != "" || !group.entries.is_empty() {
    self.groups.push({ caption: group.caption, entries: group.entries.copy(), })
  }
  for part in group.groups {
    self.groups.push(part)
  }
  self
}

///|
priv struct PositionalEntry {
  name : String
  max_count : Int32
}

///|
pub struct PositionalOptions {
  priv entries : Array[PositionalEntry]
}

///|
pub fn PositionalOptions::new() -> PositionalOptions {
  { entries: [], }
}

///|
pub fn PositionalOptions::add(
  self : PositionalOptions,
  name : String,
  max_count : Int32,
) -> PositionalOptions {
  self.entries.push({ name, max_count, })
  self
}

///|
priv struct VariableEntry {
  name : String
  value : Value
  from_default : Bool
  occurrences : Int32
}

///|
pub struct VariablesMap {
  priv entries : Array[VariableEntry]
}

///|
pub fn VariablesMap::new() -> VariablesMap {
  { entries: [], }
}

///|
fn VariablesMap::variable_index(self : VariablesMap, name : String) -> Int32? {
  for index, entry in self.entries {
    if entry.name == name {
      return Some(index)
    }
  }
  None
}

///|
pub fn VariablesMap::contains(self : VariablesMap, name : String) -> Bool {
  self.variable_index(name) is Some(_)
}

///|
pub fn VariablesMap::get(self : VariablesMap, name : String) -> Value? {
  match self.variable_index(name) {
    Some(index) => Some(self.entries[index].value)
    None => None
  }
}

///|
pub fn VariablesMap::defaulted(self : VariablesMap, name : String) -> Bool {
  match self.variable_index(name) {
    Some(index) => self.entries[index].from_default
    None => false
  }
}

///|
pub fn VariablesMap::count(self : VariablesMap, name : String) -> Int32 {
  if self.variable_index(name) is Some(_) {
    1
  } else {
    0
  }
}

///|
fn display_value(value : Value) -> String {
  match value {
    Str(text) => text
    Int(number) => number.to_string()
    UInt(number) => number.to_string()
    Double(number) => number.to_string()
    Bool(flag) => if flag { "1" } else { "0" }
    List(values) => values.map(display_value).join(", ")
  }
}

///|
fn option_label(entry : OptionEntry) -> String {
  match entry.long_name {
    Some(name) => "--" + name
    None =>
      match entry.short_name {
        Some(short) => "-" + short
        None => ""
      }
  }
}

///|
fn declared_name(entry : OptionEntry) -> String {
  match entry.name.split_once(",") {
    Some((name, _)) => name.to_owned()
    None => entry.name
  }
}

///|
fn first_piece(text : String, delimiter : String) -> String {
  match text.split_once(delimiter) {
    Some((first, _)) => first.to_owned()
    None => text
  }
}

///|
fn error(
  kind : ErrorKind,
  option : String,
  value : String,
  message : String,
) -> CliError {
  CliError(kind, option, value, message)
}

///|
fn invalid_value(entry : OptionEntry, value : String) -> CliError {
  let label = option_label(entry)
  let value_part = if value == "" { "" } else { " ('" + value + "')" }
  let choices = match entry.spec {
    Some(spec) if spec.kind == "bool" =>
      ". Valid choices are 'on|off', 'yes|no', '1|0' and 'true|false'"
    _ => ""
  }
  error(
    InvalidValue,
    label,
    value,
    "the argument" +
    value_part +
    " for option '" +
    label +
    "' is invalid" +
    choices,
  )
}

///|
fn parse_double(value : String) -> Value raise {
  Double(@string.parse_double(value)) catch {
    _ => raise InvalidArgument
  }
}

///|
fn parse_value(
  spec : ValueSpec,
  text : String,
  entry : OptionEntry,
) -> Value raise {
  if spec.kind == "string" {
    return Str(text)
  }
  if spec.kind == "path" {
    if text == "" {
      raise invalid_value(entry, text)
    }
    return Str(text)
  }
  if spec.kind == "enum" {
    for candidate in spec.enum_values {
      if candidate.to_lower() == text.to_lower() {
        return Str(candidate)
      }
    }
    raise invalid_value(entry, text)
  }
  if spec.kind == "list" {
    match spec.element {
      Some(element) => return List([parse_value(element, text, entry)])
      None => abort("list specification has no element type")
    }
  }
  if spec.kind == "custom" {
    match spec.converter {
      Some(convert) =>
        try {
          return convert(text)
        } catch {
          InvalidArgument::_ => raise invalid_value(entry, text)
          other => raise other
        }
      None => abort("custom specification has no converter")
    }
  }
  if spec.kind == "double_unlimited" {
    if text.to_lower() == "unlimited" {
      match spec.converter {
        Some(convert) => return convert(text)
        None => ()
      }
    }
  }
  if spec.kind == "bool" {
    let lowered = text.to_lower()
    if lowered == "true" ||
      lowered == "yes" ||
      lowered == "on" ||
      lowered == "1" {
      return Bool(true)
    }
    if lowered == "false" ||
      lowered == "no" ||
      lowered == "off" ||
      lowered == "0" {
      return Bool(false)
    }
    raise invalid_value(entry, text)
  }
  match spec.kind {
    "int" => {
      let value = @string.parse_int64(text) catch {
        _ => raise invalid_value(entry, text)
      }
      if value < -2147483648L || value > 2147483647L {
        raise invalid_value(entry, text)
      }
      Int(value)
    }
    "short" => {
      let value = @string.parse_int64(text) catch {
        _ => raise invalid_value(entry, text)
      }
      if value < -32768L || value > 32767L {
        raise invalid_value(entry, text)
      }
      Int(value)
    }
    "int64" =>
      Int(
        @string.parse_int64(text) catch {
          _ => raise invalid_value(entry, text)
        },
      )
    "uint" => {
      let value = @string.parse_uint64(text) catch {
        _ => raise invalid_value(entry, text)
      }
      if value > 4294967295UL {
        raise invalid_value(entry, text)
      }
      UInt(value)
    }
    "uint64" =>
      UInt(
        @string.parse_uint64(text) catch {
          _ => raise invalid_value(entry, text)
        },
      )
    "double" | "double_unlimited" =>
      Double(
        @string.parse_double(text) catch {
          _ => raise invalid_value(entry, text)
        },
      )
    _ => raise invalid_value(entry, text)
  }
}

///|
fn all_entries(options : OptionsDescription) -> Array[OptionEntry] {
  let entries = options.entries.copy()
  for group in options.groups {
    for entry in group.entries {
      entries.push(entry)
    }
  }
  entries
}

///|
fn find_name(entries : Array[OptionEntry], name : String) -> OptionEntry? {
  for entry in entries {
    if entry.long_name == Some(name) || entry.short_name == Some(name) {
      return Some(entry)
    }
  }
  None
}

///|
fn find_short(entries : Array[OptionEntry], name : String) -> OptionEntry? {
  for entry in entries {
    if entry.short_name == Some(name) {
      return Some(entry)
    }
  }
  None
}

///|
fn find_long(
  entries : Array[OptionEntry],
  spelling : String,
  raw : String,
) -> (OptionEntry, Bool) raise CliError {
  let matches : Array[OptionEntry] = []
  for entry in entries {
    match entry.long_name {
      Some(name) if name == spelling => return (entry, false)
      Some(name) if name.has_prefix(spelling) => matches.push(entry)
      _ => ()
    }
  }
  if matches.length() == 1 {
    return (matches[0], true)
  }
  if matches.length() > 1 {
    let candidates = matches
      .map(fn(entry) { "'" + option_label(entry) + "'" })
      .join(", ")
    raise error(
      AmbiguousOption,
      "--" + spelling,
      "",
      "option '--" + spelling + "' is ambiguous and matches " + candidates,
    )
  }
  raise error(UnknownOption, raw, "", "unrecognised option '" + raw + "'")
}

///|
fn store_value(
  vm : VariablesMap,
  entry : OptionEntry,
  value : Value,
  is_list : Bool,
) -> Unit raise {
  let name = declared_name(entry)
  match vm.variable_index(name) {
    Some(index) =>
      if is_list {
        let previous = vm.entries[index].value.as_list()
        let next = match value {
          List(items) => items
          item => [item]
        }
        for item in next {
          previous.push(item)
        }
        vm.entries[index] = {
          ..vm.entries[index],
          value: List(previous),
          occurrences: vm.entries[index].occurrences + 1,
        }
      } else {
        raise error(
          MultipleOccurrences,
          option_label(entry),
          "",
          "option '" +
          option_label(entry) +
          "' cannot be specified more than once",
        )
      }
    None =>
      vm.entries.push({ name, value, from_default: false, occurrences: 1, })
  }
}

///|
fn is_option_token(text : String) -> Bool {
  text.has_prefix("-") && text != "-"
}

///|
fn positional_entry(
  positional : PositionalOptions,
  counters : Array[Int32],
) -> PositionalEntry? {
  for index, entry in positional.entries {
    if entry.max_count < 0 || counters[index] < entry.max_count {
      return Some(entry)
    }
  }
  None
}

///|
fn store_positional(
  text : String,
  entries : Array[OptionEntry],
  positional : PositionalOptions,
  counters : Array[Int32],
  vm : VariablesMap,
) -> Unit raise {
  match positional_entry(positional, counters) {
    None =>
      raise error(
        TooManyPositional,
        "",
        text,
        "too many positional options have been specified on the command line",
      )
    Some(position) => {
      let declared = find_name(entries, position.name)
      match declared {
        None =>
          raise error(
            UnknownOption,
            position.name,
            text,
            "unrecognised option '" + position.name + "'",
          )
        Some(entry) => {
          for position_index, candidate in positional.entries {
            if candidate.name == position.name {
              counters[position_index] += 1
              break
            }
          }
          let spec = match entry.spec {
            Some(value) => value
            None => ValueSpec::string()
          }
          let value = parse_value(spec, text, entry)
          store_value(vm, entry, value, spec.kind == "list")
        }
      }
    }
  }
}

///|
pub fn parse_command_line(
  args : Array[String],
  options : OptionsDescription,
  positional? : PositionalOptions,
  vm : VariablesMap,
) -> Unit raise {
  let entries = all_entries(options)
  let positionals = match positional {
    Some(value) => value
    None => PositionalOptions::new()
  }
  let counters = Array::make(positionals.entries.length(), 0)
  let parsed_values = VariablesMap::new()
  let pending = args.copy()
  let mut i = 0
  let mut positional_only = false
  while i < pending.length() {
    let token = pending[i]
    if positional_only || token == "-" || !is_option_token(token) {
      store_positional(token, entries, positionals, counters, parsed_values)
      i += 1
    } else if token == "--" {
      positional_only = true
      i += 1
    } else if token.has_prefix("--") {
      let body = token[2:].to_owned()
      let spelling = first_piece(body, "=")
      let (entry, abbreviated) = find_long(entries, spelling, token)
      let attached = match body.split_once("=") {
        Some((_, rest)) => Some(rest.to_owned())
        None => None
      }
      let value = consume_option(
        entry, attached, pending, i, abbreviated, parsed_values,
      )
      i += value
    } else {
      let cluster = token[1:].to_owned()
      let mut offset = 0
      let mut consumed = 1
      while offset < cluster.length() {
        let short = cluster[offset:offset + 1].to_owned()
        let entry = match find_short(entries, short) {
          Some(found) => found
          None =>
            raise error(
              UnknownOption,
              "-" + short,
              "",
              "unrecognised option '-" + short + "'",
            )
        }
        let tail = cluster[offset + 1:].to_owned()
        let takes_value = entry.spec is Some(spec) && !spec.is_switch
        let attached = if tail.has_prefix("=") {
          Some(tail[1:].to_owned())
        } else if takes_value && tail != "" {
          Some(tail)
        } else {
          None
        }
        consumed = consume_option(
          entry, attached, pending, i, false, parsed_values,
        )
        if takes_value {
          break
        }
        offset += 1
      }
      i += consumed
    }
  }
  for entry in entries {
    let name = declared_name(entry)
    if parsed_values.variable_index(name) is None &&
      vm.variable_index(name) is None {
      match entry.spec {
        Some(spec) =>
          match spec.default {
            Some(value) =>
              parsed_values.entries.push({
                name,
                value,
                from_default: true,
                occurrences: 1,
              })
            None => ()
          }
        None => ()
      }
    }
  }
  for value in parsed_values.entries {
    vm.entries.push(value)
  }
}

///|
fn consume_option(
  entry : OptionEntry,
  attached : String?,
  args : Array[String],
  index : Int32,
  abbreviated : Bool,
  vm : VariablesMap,
) -> Int32 raise {
  let label = option_label(entry)
  let next = args.get(index + 1).filter(fn(text) { !is_option_token(text) })
  match entry.spec {
    None => {
      match attached {
        Some("") =>
          raise error(
            ExplicitValueExpected,
            label,
            "",
            "the argument for option '" +
            label +
            "' should follow immediately after the equal sign",
          )
        Some(_) => {
          let full = if abbreviated { "abbreviated" } else { "unabbreviated" }
          raise error(
            UnexpectedArgument,
            label,
            "",
            "the " +
            full +
            " option '" +
            label +
            "' does not take any arguments",
          )
        }
        None => ()
      }
      store_value(vm, entry, Bool(true), false)
      1
    }
    Some(spec) => {
      if spec.multitoken_values && attached is None && next is None {
        raise error(
          AtLeastOneValue,
          label,
          "",
          "option '" + label + "' requires at least one argument",
        )
      }
      if spec.is_switch {
        if attached is Some(_) {
          let spelling = if abbreviated {
            "abbreviated"
          } else {
            "unabbreviated"
          }
          raise error(
            UnexpectedArgument,
            label,
            "",
            "the " +
            spelling +
            " option '" +
            label +
            "' does not take any arguments",
          )
        }
        let switch_value = spec.implicit.unwrap_or(Bool(true))
        store_value(vm, entry, switch_value, false)
        1
      } else if spec.multitoken_values {
        let values : Array[Value] = []
        let element = spec.element.unwrap_or(spec)
        match attached {
          Some(text) => values.push(parse_value(element, text, entry))
          None => ()
        }
        let mut j = index + 1
        while j < args.length() && !is_option_token(args[j]) {
          values.push(parse_value(element, args[j], entry))
          j += 1
        }
        if values.length() == 0 {
          raise error(
            AtLeastOneValue,
            label,
            "",
            "option '" + label + "' requires at least one argument",
          )
        }
        if values.length() > 1 && spec.kind != "enum" && spec.kind != "list" {
          raise error(
            MultipleValues,
            label,
            "",
            "option '" + label + "' only takes a single argument",
          )
        }
        let stored = if values.length() == 1 &&
          spec.kind != "enum" &&
          spec.kind != "list" {
          values[0]
        } else {
          List(values)
        }
        store_value(vm, entry, stored, spec.kind == "list")
        j - index
      } else {
        let (converted, consumed) = match (attached, next, spec.implicit) {
          (Some(text), _, _) => (parse_value(spec, text, entry), 1)
          (None, Some(text), _) => (parse_value(spec, text, entry), 2)
          (None, None, Some(value)) => (value, 1)
          (None, None, None) =>
            raise error(
              MissingArgument,
              label,
              "",
              "the required argument for option '" + label + "' is missing",
            )
        }
        store_value(vm, entry, converted, spec.kind == "list")
        consumed
      }
    }
  }
}

///|
pub fn notify(
  vm : VariablesMap,
  options : OptionsDescription,
) -> Unit raise CliError {
  for entry in all_entries(options) {
    match entry.spec {
      Some(spec) if spec.required_value &&
        vm.variable_index(declared_name(entry)) is None => {
        let label = option_label(entry)
        raise error(
          RequiredOption,
          label,
          "",
          "the option '" + label + "' is required but missing",
        )
      }
      _ => ()
    }
  }
}

///|
fn format_entry(entry : OptionEntry) -> String {
  let base = match (entry.short_name, entry.long_name) {
    (Some(short), Some(long)) => "  -" + short + " [ --" + long + " ]"
    (None, Some(long)) => "  --" + long
    (Some(short), None) => "  -" + short
    _ => "  "
  }
  match entry.spec {
    None => base
    Some(spec) =>
      if spec.is_switch {
        base
      } else if spec.implicit is Some(value) {
        base + " [=arg(=" + display_value(value) + ")]"
      } else {
        let default = match spec.default {
          Some(value) =>
            " (=" + spec.default_display.unwrap_or(display_value(value)) + ")"
          None => ""
        }
        base + " arg" + default
      }
  }
}

///|
fn wrap_words(text : String, width : Int32, indent : String) -> String {
  let result = StringBuilder()
  let mut line = ""
  for word_view in text.split(" ") {
    let word = word_view.to_owned()
    if word == "" {
      continue
    }
    if line == "" {
      line = word
    } else if line.length() + 1 + word.length() <= width {
      line = line + " " + word
    } else {
      result.write_string(line + "\n" + indent)
      line = word
    }
  }
  result.write_string(line)
  result.to_string()
}

///|
pub fn OptionsDescription::format_help(
  self : OptionsDescription,
  width? : Int32,
) -> String {
  let page_width = width.unwrap_or(80)
  let entries = all_entries(self)
  let longest = entries.fold(init=23, fn(maximum, entry) {
    max_int(maximum, format_entry(entry).length())
  })
  let name_width = max_int(0, min_int(longest, page_width - 41))
  let desc_column = name_width + 1
  let output = StringBuilder()
  if self.caption != "" {
    output.write_string(self.caption + ":\n")
  }
  let sections : Array[OptionGroup] = []
  if !self.entries.is_empty() {
    sections.push({ caption: "", entries: self.entries, })
  }
  for group in self.groups {
    sections.push(group)
  }
  for group_index, group in sections {
    if group_index > 0 {
      output.write_string("\n")
    }
    if group.caption != "" {
      output.write_string(group.caption + ":\n")
    }
    for entry in group.entries {
      let name = format_entry(entry)
      let description = entry.description
      if name.length() < desc_column {
        let padding = String::make(desc_column - name.length(), ' ')
        output.write_string(
          name +
          padding +
          wrap_words(
            description,
            max_int(1, page_width - desc_column),
            String::make(desc_column, ' '),
          ) +
          "\n",
        )
      } else {
        output.write_string(
          name +
          "\n" +
          String::make(desc_column, ' ') +
          wrap_words(
            description,
            max_int(1, page_width - desc_column),
            String::make(desc_column, ' '),
          ) +
          "\n",
        )
      }
    }
  }
  output.to_string()
}

///|
fn max_int(left : Int32, right : Int32) -> Int32 {
  if left > right {
    left
  } else {
    right
  }
}

///|
fn min_int(left : Int32, right : Int32) -> Int32 {
  if left < right {
    left
  } else {
    right
  }
}
