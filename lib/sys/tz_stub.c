#include <moonbit.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#if defined(_WIN32) || defined(WIN32)
#include <windows.h>
#define timezone_set(value) _putenv_s("TZ", value)
#define timezone_refresh() _tzset()
#else
#define timezone_set(value) setenv("TZ", value, 1)
#define timezone_refresh() tzset()
#endif

static int64_t days_from_civil(int year, unsigned month, unsigned day) {
  year -= month <= 2;
  const int era = (year >= 0 ? year : year - 399) / 400;
  const unsigned year_of_era = (unsigned)(year - era * 400);
  const unsigned day_of_year =
      (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1;
  const unsigned day_of_era = year_of_era * 365 + year_of_era / 4 -
                               year_of_era / 100 + day_of_year;
  return (int64_t)era * 146097 + (int64_t)day_of_era - 719468;
}

static int32_t utc_offset(const struct tm *local, const struct tm *utc) {
  int64_t local_seconds =
      days_from_civil(local->tm_year + 1900, (unsigned)local->tm_mon + 1,
                      (unsigned)local->tm_mday) * 86400 +
      local->tm_hour * 3600 + local->tm_min * 60 + local->tm_sec;
  int64_t utc_seconds =
      days_from_civil(utc->tm_year + 1900, (unsigned)utc->tm_mon + 1,
                      (unsigned)utc->tm_mday) * 86400 +
      utc->tm_hour * 3600 + utc->tm_min * 60 + utc->tm_sec;
  return (int32_t)(local_seconds - utc_seconds);
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t moonroute_local_time(moonbit_bytes_t timezone,
                                     int64_t utc_seconds) {
  moonbit_bytes_t result = moonbit_make_bytes(32, 0);
  int32_t fields[8] = {0};
  const char *old_timezone = getenv("TZ");
  char *saved_timezone = NULL;
  int had_timezone = old_timezone != NULL;
  if (had_timezone) {
    size_t timezone_length = strlen(old_timezone);
    saved_timezone = (char *)malloc(timezone_length + 1);
    if (saved_timezone != NULL) {
      memcpy(saved_timezone, old_timezone, timezone_length + 1);
    }
  }
  if (had_timezone && saved_timezone == NULL) {
    fields[0] = 1;
    memcpy(result, fields, sizeof(fields));
    return result;
  }

  if (timezone_set((const char *)timezone) != 0) {
    fields[0] = 1;
  } else {
    timezone_refresh();
    time_t timestamp = (time_t)utc_seconds;
    struct tm local;
    struct tm utc;
#if defined(_WIN32) || defined(WIN32)
    int local_ok = localtime_s(&local, &timestamp) == 0;
    int utc_ok = gmtime_s(&utc, &timestamp) == 0;
#else
    int local_ok = localtime_r(&timestamp, &local) != NULL;
    int utc_ok = gmtime_r(&timestamp, &utc) != NULL;
#endif
    if (!local_ok || !utc_ok) {
      fields[0] = 1;
    } else {
      fields[1] = local.tm_year + 1900;
      fields[2] = local.tm_mon + 1;
      fields[3] = local.tm_mday;
      fields[4] = local.tm_hour;
      fields[5] = local.tm_min;
      fields[6] = local.tm_sec;
      fields[7] = utc_offset(&local, &utc);
    }
  }

  if (had_timezone) {
    timezone_set(saved_timezone);
  } else {
    timezone_set("");
#if !defined(_WIN32) && !defined(WIN32)
    unsetenv("TZ");
#endif
  }
  timezone_refresh();
  free(saved_timezone);
  memcpy(result, fields, sizeof(fields));
  return result;
}
