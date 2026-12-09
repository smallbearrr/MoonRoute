// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/opening_hours_parsing.cpp

///|
fn test_time(
  year : Int32,
  month : Int32,
  day : Int32,
  hour : Int32,
  minute : Int32,
  second~ : Int32 = 0,
) -> CivilTime {
  let adjusted_year = if month < 3 { year - 1 } else { year }
  let month_offsets : FixedArray[Int32] = [0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4]
  let weekday = (
      adjusted_year +
      adjusted_year / 4 -
      adjusted_year / 100 +
      adjusted_year / 400 +
      month_offsets[month - 1] +
      day
    ) %
    7
  { year, month, day, weekday, hour, minute, second, }
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_grammar" {
  let examples = [
    "Apr 10-Jun 15", "Apr 10-15 off", "Jun 08:00-14:00", "24/7", "Mo-Sa", "Sa-Su 00:00-24:00",
    "Mo-Fr 08:30-20:00", "Mo 10:00-12:00,12:30-15:00; Tu-Fr 08:00-12:00,12:30-15:00; Sa 08:00-12:00",
    "Mo-Su 08:00-18:00; Apr 10-15 off; Jun 08:00-14:00; Aug off; Dec 25 off", "Mo-Sa 10:00-20:00; Tu off",
    "Mo-Sa 10:00-20:00; Tu 10:00-14:00", "sunrise-(sunset-01:30)", "Su 10:00+", "Mo-Sa 08:00-13:00,14:00-17:00 || \"by appointment\"",
    "Su-Tu 11:00-01:00, We-Th 11:00-03:00, Fr 11:00-06:00, Sa 11:00-07:00", "week 01-53/2 Fr 09:00-12:00; week 02-52/2 We 09:00-12:00",
    "Mo-Su,PH 15:00-03:00; easter -2 days off", "08:30-12:30,15:30-20:00", "Tu,Th 16:00-20:00",
    "2016 Feb-2017 Dec", "2016-2017", "Mo,Tu,Th,Fr 12:00-18:00;Sa 12:00-17:00; Th[3] off; Th[-1] off",
    "Sep 15+Sa-Oct Su[1]; Oct 01-03", "Aug 15-Jun 15: Mo-Fr 07:30-09:30,13:30-15:30",
    "Mo-Fr 07:00-08:30,14:30-15:30; SH off", "Jun 07: 08:30",
  ]
  for example in examples {
    if parse_opening_hours(example).length() == 0 {
      fail("unparsed opening hours sample: \{example}")
    }
  }
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_rules_grouping" {
  let first = parse_opening_hours("Su-Th 11:00-03:00, Fr-Sa 11:00-05:00")
  assert_eq(first.length(), 2)
  assert_eq(first[0].times.length(), 1)
  assert_eq(first[0].weekdays.length(), 1)
  assert_eq(first[0].monthdays.length(), 0)
  assert_eq(first[1].times.length(), 1)
  assert_eq(first[1].weekdays.length(), 1)
  assert_eq(first[1].monthdays.length(), 0)
  let second = parse_opening_hours("Su-Th,Fr-Sa 11:00-12:00,14:00-05:00")
  assert_eq(second.length(), 1)
  assert_eq(second[0].times.length(), 2)
  assert_eq(second[0].weekdays.length(), 2)
  assert_eq(second[0].monthdays.length(), 0)
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_time_and_weekday" {
  let hours = parse_opening_hours("Mo-Fr 08:30-20:00")
  assert_true(check_opening_hours(hours, test_time(2016, 12, 14, 12, 32)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 14, 21, 32)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 17, 12, 32)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 18, 12, 32)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 19, 8, 30)))
  assert_false(
    check_opening_hours(hours, test_time(2016, 12, 19, 8, 29, second=59)),
  )
  assert_true(
    check_opening_hours(hours, test_time(2016, 12, 23, 19, 59, second=59)),
  )
  assert_false(check_opening_hours(hours, test_time(2016, 12, 23, 20, 0)))
  let sunday_late_close = parse_opening_hours("Su 00:00-23:59")
  assert_false(
    check_opening_hours(sunday_late_close, test_time(2017, 7, 29, 12, 57)),
  )
  assert_true(
    check_opening_hours(sunday_late_close, test_time(2017, 7, 30, 19, 47)),
  )
  assert_false(
    check_opening_hours(sunday_late_close, test_time(2017, 7, 30, 23, 59)),
  )
  assert_false(
    check_opening_hours(sunday_late_close, test_time(2017, 7, 31, 5, 52)),
  )
  assert_false(
    check_opening_hours(sunday_late_close, test_time(2017, 7, 31, 0, 0)),
  )
  let sunday_all_day = parse_opening_hours("Su 00:00-24:00")
  assert_false(
    check_opening_hours(sunday_all_day, test_time(2017, 7, 29, 23, 59)),
  )
  assert_true(
    check_opening_hours(sunday_all_day, test_time(2017, 7, 30, 19, 47)),
  )
  assert_true(
    check_opening_hours(sunday_all_day, test_time(2017, 7, 30, 23, 59)),
  )
  assert_false(
    check_opening_hours(sunday_all_day, test_time(2017, 7, 31, 0, 0)),
  )
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_only_weekdays" {
  let sunday = parse_opening_hours("Su")
  assert_false(check_opening_hours(sunday, test_time(2017, 7, 29, 23, 59)))
  assert_true(check_opening_hours(sunday, test_time(2017, 7, 30, 19, 47)))
  assert_true(check_opening_hours(sunday, test_time(2017, 7, 30, 23, 59)))
  assert_false(check_opening_hours(sunday, test_time(2017, 7, 31, 0, 0)))
  assert_false(check_opening_hours(sunday, test_time(2017, 7, 29, 12, 57)))
  let monday_to_saturday = parse_opening_hours("Mo-Sa")
  assert_true(
    check_opening_hours(monday_to_saturday, test_time(2017, 7, 28, 9, 11)),
  )
  assert_true(
    check_opening_hours(monday_to_saturday, test_time(2017, 7, 29, 23, 59)),
  )
  assert_false(
    check_opening_hours(monday_to_saturday, test_time(2017, 7, 30, 19, 47)),
  )
  assert_false(
    check_opening_hours(monday_to_saturday, test_time(2017, 7, 30, 23, 59)),
  )
  let weekend_wrap = parse_opening_hours("Sa-Mo")
  assert_false(check_opening_hours(weekend_wrap, test_time(2017, 7, 28, 9, 11)))
  assert_true(check_opening_hours(weekend_wrap, test_time(2017, 7, 29, 23, 59)))
  assert_true(check_opening_hours(weekend_wrap, test_time(2017, 7, 30, 19, 47)))
  assert_true(check_opening_hours(weekend_wrap, test_time(2017, 7, 30, 23, 59)))
  assert_true(check_opening_hours(weekend_wrap, test_time(2017, 7, 31, 0, 0)))
  assert_false(check_opening_hours(weekend_wrap, test_time(2017, 8, 1, 10, 24)))
  let selected = parse_opening_hours("Mo-We,Sa")
  assert_false(check_opening_hours(selected, test_time(2017, 7, 28, 9, 11)))
  assert_true(check_opening_hours(selected, test_time(2017, 7, 29, 23, 59)))
  assert_false(check_opening_hours(selected, test_time(2017, 7, 30, 19, 47)))
  assert_false(check_opening_hours(selected, test_time(2017, 7, 30, 23, 59)))
  assert_true(check_opening_hours(selected, test_time(2017, 7, 31, 0, 0)))
  assert_true(check_opening_hours(selected, test_time(2017, 8, 1, 10, 24)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_year_month" {
  let hours = parse_opening_hours("2016 Feb-2017 Dec")
  assert_false(check_opening_hours(hours, test_time(2016, 1, 31, 12, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 14, 12, 32)))
  assert_true(check_opening_hours(hours, test_time(2017, 12, 31, 12, 32)))
  assert_false(check_opening_hours(hours, test_time(2018, 1, 1, 12, 32)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_year_monthday" {
  let hours = parse_opening_hours("2019 Apr 10-Jun 15")
  assert_false(check_opening_hours(hours, test_time(2017, 4, 16, 17, 59)))
  assert_false(check_opening_hours(hours, test_time(2019, 4, 9, 23, 59)))
  assert_true(check_opening_hours(hours, test_time(2019, 4, 16, 0, 0)))
  assert_true(check_opening_hours(hours, test_time(2019, 6, 15, 0, 0)))
  assert_false(check_opening_hours(hours, test_time(2019, 6, 16, 0, 0)))
  assert_false(check_opening_hours(hours, test_time(2020, 4, 16, 0, 0)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_year_monthday_time_and_weekday" {
  let hours = parse_opening_hours("2017 Feb-May Sa-Tu 08:00-18:00")
  assert_false(check_opening_hours(hours, test_time(2016, 12, 12, 12, 32)))
  assert_false(check_opening_hours(hours, test_time(2017, 1, 31, 23, 59)))
  assert_false(check_opening_hours(hours, test_time(2017, 2, 1, 8, 0)))
  assert_true(check_opening_hours(hours, test_time(2017, 2, 4, 9, 0)))
  assert_true(check_opening_hours(hours, test_time(2017, 2, 7, 9, 0)))
  assert_false(check_opening_hours(hours, test_time(2017, 2, 8, 9, 0)))
  assert_true(check_opening_hours(hours, test_time(2017, 4, 16, 17, 59)))
  assert_false(check_opening_hours(hours, test_time(2017, 6, 1, 0, 0)))
  assert_false(check_opening_hours(hours, test_time(2018, 3, 4, 12, 32)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_time_plus" {
  let hours = parse_opening_hours("08:00+")
  assert_false(check_opening_hours(hours, test_time(2016, 12, 12, 7, 59)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 12, 8, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 12, 23, 59)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_off" {
  let hours = parse_opening_hours(
    "08:00-20:00; 12:00-14:30 off; 12:30-13:30 open",
  )
  assert_false(check_opening_hours(hours, test_time(2016, 12, 12, 7, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 12, 8, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 12, 12, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 12, 13, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 12, 13, 30)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 12, 14, 30)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 12, 20, 0)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_overnight_multiple_times" {
  let hours = parse_opening_hours("20 08:00-10:00,20:00-03:00")
  assert_false(check_opening_hours(hours, test_time(2016, 12, 20, 2, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 20, 7, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 20, 9, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 20, 12, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 20, 21, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 21, 2, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 21, 7, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 21, 9, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 21, 21, 0)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_overnight_weekdays" {
  let hours = parse_opening_hours("Mo-Fr 20:00-03:00")
  assert_false(check_opening_hours(hours, test_time(2016, 12, 12, 2, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 17, 2, 0)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_overnight_days" {
  let hours = parse_opening_hours("Dec 12-17 20:00-03:00")
  assert_eq(hours[0].monthdays[0].from.day, 12)
  assert_eq(hours[0].monthdays[0].to.day, 17)
  assert_false(check_opening_hours(hours, test_time(2016, 12, 12, 2, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 12, 20, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 17, 2, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 17, 20, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 18, 2, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 18, 20, 0)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_extended_hours_overlapping" {
  let hours = parse_opening_hours("Dec 20 08:00-44:00")
  assert_false(check_opening_hours(hours, test_time(2016, 12, 19, 7, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 20, 7, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 21, 7, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 22, 7, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 19, 8, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 20, 8, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 21, 8, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 22, 8, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 19, 20, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 20, 20, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 21, 20, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 22, 20, 0)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_extended_hours_nonoverlapping" {
  let hours = parse_opening_hours("Dec 20 20:00-32:00")
  assert_false(check_opening_hours(hours, test_time(2016, 12, 19, 7, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 20, 7, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 21, 7, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 22, 7, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 19, 8, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 20, 8, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 21, 8, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 22, 8, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 19, 20, 0)))
  assert_true(check_opening_hours(hours, test_time(2016, 12, 20, 20, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 21, 20, 0)))
  assert_false(check_opening_hours(hours, test_time(2016, 12, 22, 20, 0)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_inverted_date_range" {
  let hours = parse_opening_hours(
    "Aug 15-Jun 15: Mo-Fr 07:30-09:30,13:30-15:30",
  )
  assert_eq(hours[0].monthdays[0].from.month, 8)
  assert_eq(hours[0].monthdays[0].from.day, 15)
  assert_eq(hours[0].monthdays[0].to.month, 6)
  assert_eq(hours[0].monthdays[0].to.day, 15)
  assert_true(
    hours[0].monthdays[0].is_in_range(test_time(2018, 4, 3, 9, 0), true, false),
  )
  assert_false(check_opening_hours(hours, test_time(2018, 7, 3, 7, 0)))
  assert_false(check_opening_hours(hours, test_time(2018, 7, 3, 9, 0)))
  assert_true(check_opening_hours(hours, test_time(2018, 4, 3, 9, 0)))
  assert_true(check_opening_hours(hours, test_time(2018, 9, 3, 14, 0)))
  assert_true(check_opening_hours(hours, test_time(2018, 6, 13, 9, 0)))
  assert_false(check_opening_hours(hours, test_time(2018, 6, 16, 9, 0)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_school_hours" {
  let hours = parse_opening_hours("Mo-Fr 07:00-08:30,14:30-15:30; SH off")
  assert_false(check_opening_hours(hours, test_time(2018, 7, 3, 6, 0)))
  assert_false(check_opening_hours(hours, test_time(2018, 7, 3, 9, 0)))
  assert_true(check_opening_hours(hours, test_time(2018, 4, 3, 8, 0)))
  assert_true(check_opening_hours(hours, test_time(2018, 9, 3, 15, 0)))
  assert_false(check_opening_hours(hours, test_time(2018, 9, 2, 15, 0)))
}

///|
test "unit_tests/util/opening_hours_parsing.cpp::opening_hours/check_opening_hours_grammar_incorrect_correct" {
  let invalid = [
    "7/8-23", "0600-1800", "Mo-Fr, 07:00-09:00", "07;00-2;00pm", "08.00-16.00, public room till 03.00 a.m",
    "09:00-21:00 TEL/072(360)3200", "10:00 - 13:30 / 17:00 - 20:30", "April-September; Mo-Fr 09:00-13:00, 14:00-18:00, Sa 10:00-13:00",
    "Dining in: 6am to 11pm; Drive thru: 24/7", "MWThF: 1200-1800; SaSu: 1200-1700",
    "BAR: Su-Mo 18:00-02:00; Tu-Th 18:00-03:00", "Jun 07:08:30",
  ]
  for sample in invalid {
    if parse_opening_hours(sample).length() != 0 {
      fail("accepted incorrect opening hours sample: \{sample}")
    }
  }
  let valid = [
    "Mo-Su 08:00-23:00", "06:00-18:00", "Mo-Fr 07:00-09:00", "07:00-14:00", "08:00-16:00 open \"public room\"",
    "09:00-21:00 \"call us\"", "10:00-13:30,17:00-20:30", "Apr-Sep: Mo-Fr 09:00-13:00,14:00-18:00; Apr-Sep: Sa 10:00-13:00",
    "06:00-23:00 open \"Dining in\" || 00:00-24:00 open \"Drive-through\"", "Mo,We,Th,Fr 12:00-18:00; Sa-Su 12:00-17:00",
    "Tu-Th 20:00-03:00 open \"Club and bar\"; Fr-Sa 20:00-04:00 open \"Club and bar\" || Su-Mo 18:00-02:00 open \"bar\" || Tu-Th 18:00-03:00 open \"bar\" || Fr-Sa 18:00-04:00 open \"bar\"",
    "08:00-16:00 open, 16:00-03:00 off \"public room\"", "Jun 07:08",
  ]
  for sample in valid {
    if parse_opening_hours(sample).length() == 0 {
      fail("failed to parse normalized opening hours sample: \{sample}")
    }
  }
}
