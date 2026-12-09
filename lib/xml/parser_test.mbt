// MoonRoute infrastructure, no OSRM source.

///|
fn recording_handler(events : Array[String]) -> @xml.Handler {
  {
    start_element: (name : String, attributes : Array[@xml.Attribute]) => {
      let mut event = "start:" + name
      for attribute in attributes {
        event = event + ":" + attribute.name + "=" + attribute.value
      }
      events.push(event)
    },
    end_element: (name : String) => events.push("end:" + name),
    character_data: (text : String) => events.push("text:" + text),
  }
}

///|
fn coalesce_text_events(events : Array[String]) -> Array[String] {
  let result : Array[String] = []
  for event in events {
    if event.has_prefix("text:") &&
      result.length() > 0 &&
      result[result.length() - 1].has_prefix("text:") {
      let index = result.length() - 1
      result[index] = result[index] + event[5:].to_owned()
    } else {
      result.push(event)
    }
  }
  result
}

///|
test "parses nested document and ordered attributes" {
  let events : Array[String] = []
  let source = "<osm generator='sample' version=\"1\"><node id='7'>é&amp;z</node></osm>"
  @xml.parse_all(@utf8.encode(source)[:], recording_handler(events))
  assert_true(events[0] == "start:osm:generator=sample:version=1")
  assert_true(events[1] == "start:node:id=7")
  assert_true(events[2] == "text:é&z")
  assert_true(events[3] == "end:node")
  assert_true(events[4] == "end:osm")
}

///|
test "one byte chunks preserve the event stream" {
  let source = "<r a='&lt;'>café&#33;</r>"
  let whole_events : Array[String] = []
  @xml.parse_all(@utf8.encode(source)[:], recording_handler(whole_events))
  let byte_events : Array[String] = []
  let parser = @xml.Parser::new(recording_handler(byte_events))
  let bytes = @utf8.encode(source)
  let mut failure = ""
  let mut byte_offset = 0
  try {
    for i in 0..<bytes.length() {
      byte_offset = i
      parser.feed(bytes[i:i + 1])
    }
    parser.finish()
  } catch {
    @xml.XmlError::XmlError(message, line~, column~) =>
      failure = "byte \{byte_offset}: \{message} at \{line}:\{column}"
    _ => failure = "other error"
  }
  assert_eq(failure, "")
  assert_true(
    coalesce_text_events(whole_events) == coalesce_text_events(byte_events),
  )
}

///|
test "skips declarations comments and doctype while reading cdata" {
  let events : Array[String] = []
  let source = "<?xml version='1.0'?><!DOCTYPE r [<!ENTITY ignored 'no'>]><!--skip--><r><![CDATA[x<&]]>é&amp;</r>"
  @xml.parse_all(@utf8.encode(source)[:], recording_handler(events))
  assert_true(events[0] == "start:r")
  assert_true(events[1] == "text:x<&")
  assert_true(events[2] == "text:é&")
  assert_true(events[3] == "end:r")
}

///|
test "matches the full event stream for embedded map sample" {
  let events : Array[String] = []
  @xml.parse_all(@utf8.encode(cucumber_map)[:], recording_handler(events))
  let expected : Array[String] = [
    "start:osm:generator=sample:version=0.6", "text:\n  ", "start:node:id=1:lat=1.25:lon=2.5:changeset=5",
    "text:\n    ", "start:tag:k=name:v=Harbor", "end:tag", "text:\n  ", "end:node",
    "text:\n  ", "start:way:id=2", "text:\n    ", "start:nd:ref=1:lon=2.5:lat=1.25",
    "end:nd", "text:\n    ", "start:tag:k=highway:v=service", "end:tag", "text:\n  ",
    "end:way", "text:\n  ", "start:relation:id=3", "text:\n    ", "start:member:type=way:ref=2:role=outer",
    "end:member", "text:\n    ", "start:tag:k=type:v=multipolygon", "end:tag", "text:\n  ",
    "end:relation", "text:\n", "end:osm",
  ]
  assert_eq(events, expected)
}

///|
test "matches the full event stream for embedded markup sample" {
  let events : Array[String] = []
  @xml.parse_all(@utf8.encode(markup_sample)[:], recording_handler(events))
  let expected : Array[String] = [
    "start:r:a=one & two", "text:café", "text:<raw>&text", "text:!", "end:r",
  ]
  assert_eq(coalesce_text_events(events), coalesce_text_events(expected))
}

///|
test "keeps events equal across byte boundaries" {
  let documents : Array[String] = [
    "<r a='1'><x/></r>", "\u{FEFF}<r a='é😀'>é&amp;中</r>", markup_sample, cucumber_map,
  ]
  for document in documents {
    let whole : Array[String] = []
    @xml.parse_all(@utf8.encode(document)[:], recording_handler(whole))
    let pieces : Array[String] = []
    let parser = @xml.Parser::new(recording_handler(pieces))
    let bytes = @utf8.encode(document)
    for index in 0..<bytes.length() {
      parser.feed(bytes[index:index + 1])
    }
    parser.finish()
    assert_eq(whole, pieces)
  }
}

///|
test "decodes all predefined entities and preserves referenced whitespace" {
  let events : Array[String] = []
  let source = "<p:r\tfirst='a\tb\r\nc\rd\ne&#9;&#xA;&#13;'\nsecond=\"&lt;&gt;&amp;&quot;&apos;😀>\">&lt;&gt;&amp;&quot;&apos;&#65;&#x1F600;\r\nA\rB</p:r>"
  @xml.parse_all(@utf8.encode(source)[:], recording_handler(events))
  assert_eq(events, [
    "start:p:r:first=a b c d e\t\n\r:second=<>&\"'😀>", "text:<>&\"'A😀\nA\nB",
    "end:p:r",
  ])
}

///|
test "skips external identifiers and quoted delimiters in an internal subset" {
  let events : Array[String] = []
  let source = "<?prelude ping?><!DOCTYPE r SYSTEM 'never-open.xml' [<!-- ] > --><?inner ] >?><!ENTITY ignored 'x]>y'>]><r><![CDATA[a\r\nb\rc]]></r><?after?>"
  @xml.parse_all(@utf8.encode(source)[:], recording_handler(events))
  assert_eq(events, ["start:r", "text:a\r\nb\rc", "end:r"])
}

///|
test "reports empty input" {
  let events : Array[String] = []
  let result = try {
    @xml.parse_all(@utf8.encode("")[:], recording_handler(events))
    false
  } catch {
    _ => true
  }
  assert_true(result)
}
