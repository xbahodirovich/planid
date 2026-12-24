/// Date helpers for due-date logic. Due dates are date-only values in
/// local time.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

bool isBefore(DateTime d, DateTime reference) =>
    dateOnly(d).isBefore(dateOnly(reference));

bool isAfter(DateTime d, DateTime reference) =>
    dateOnly(d).isAfter(dateOnly(reference));
