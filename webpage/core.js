// Rules for the glance page on Meta Ray-Ban Display: times at the place, next prayer, Ramadan rows, card text.
// Pure functions, no DOM; the same rules as GlassesCore (Swift) and glasses-core (Kotlin).

const FIVE = ["fajr", "dhuhr", "asr", "maghrib", "isha"];
const ALL = ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"];
const NAMES = { fajr: "Fajr", sunrise: "Sunrise", dhuhr: "Dhuhr", asr: "Asr", maghrib: "Maghrib", isha: "Isha" };

/** "6:05 am" -> minutes since midnight, or null. */
export function parseClock(text) {
  const m = /^\s*(\d{1,2}):(\d{2})\s*(am|pm)?\s*$/i.exec(String(text ?? ""));
  if (!m) return null;
  let h = Number(m[1]);
  const min = Number(m[2]);
  const mer = m[3]?.toLowerCase();
  if (min > 59 || h > 23) return null;
  if (mer) { if (h < 1 || h > 12) return null; h = (h % 12) + (mer === "pm" ? 12 : 0); }
  return h * 60 + min;
}

/** The API writes dates unpadded ("2026-12-6"). */
export function parseDate(text) {
  const m = /^(\d{4})-(\d{1,2})-(\d{1,2})$/.exec(String(text ?? ""));
  return m ? { y: Number(m[1]), m: Number(m[2]), d: Number(m[3]) } : null;
}

function offsetMinutes(ms, zone) {
  const parts = new Intl.DateTimeFormat("en-US", { timeZone: zone, hourCycle: "h23", year: "numeric", month: "numeric", day: "numeric", hour: "numeric", minute: "numeric", second: "numeric" })
    .formatToParts(new Date(ms)).reduce((o, p) => (p.type !== "literal" ? { ...o, [p.type]: Number(p.value) } : o), {});
  return (Date.UTC(parts.year, parts.month - 1, parts.day, parts.hour, parts.minute, parts.second) - ms) / 60000;
}

/** Wall-clock time at the place -> epoch milliseconds. Never uses the device's zone. */
export function zonedToEpoch({ y, m, d }, minutes, zone) {
  const guess = Date.UTC(y, m - 1, d, 0, minutes);
  let ms = guess - offsetMinutes(guess, zone) * 60000;
  ms = guess - offsetMinutes(ms, zone) * 60000;
  return ms;
}

export function clockText(ms, zone, use24Hour = false, meridiem = true) {
  const p = new Intl.DateTimeFormat("en-US", { timeZone: zone, hourCycle: "h23", hour: "numeric", minute: "numeric" }).formatToParts(new Date(ms))
    .reduce((o, x) => ({ ...o, [x.type]: Number(x.value) }), {});
  const mm = String(p.minute).padStart(2, "0");
  if (use24Hour) return `${String(p.hour).padStart(2, "0")}:${mm}`;
  return `${p.hour % 12 === 0 ? 12 : p.hour % 12}:${mm}` + (meridiem ? (p.hour < 12 ? " am" : " pm") : "");
}

export function minutesUntil(ms, now) { return Math.max(1, Math.ceil((ms - now) / 60000)); }

export function countdownText(min) {
  if (min < 60) return `in ${min} min`;
  const h = Math.floor(min / 60), m = min % 60;
  return m === 0 ? `in ${h} h` : `in ${h} h ${String(m).padStart(2, "0")} min`;
}

/** Hijri month 9 is Ramadan; `adjust` is the user's -2..+2 days. Returns the day of Ramadan (1..30) or null. */
export function ramadanDay(hijriDate, adjust = 0) {
  const m = /^(\d{4})-(\d{1,2})-(\d{1,2})$/.exec(String(hijriDate ?? ""));
  if (!m) return null;
  let month = Number(m[2]), day = Number(m[3]) + adjust;
  if (day < 1) { month -= 1; day += 30; } else if (day > 30) { month += 1; day -= 30; }
  return month === 9 ? day : null;
}

/**
 * One API item -> absolute times. Isha written after midnight (Oslo in June) belongs to the next day; Imsak equal to Fajr is no
 * separate Imsak.
 */
export function buildDay(item, zone, adjust = 0) {
  const date = parseDate(item.date_for);
  if (!date) return null;
  const t = {};
  let prev = -1;
  for (const key of ALL) {
    const minutes = parseClock(key === "sunrise" ? item.shurooq : item[key]); // the API calls sunrise "shurooq"
    if (minutes == null) return null;
    const next = { ...date };
    if (minutes < prev && key === "isha") { const n = new Date(Date.UTC(date.y, date.m - 1, date.d + 1)); next.y = n.getUTCFullYear(); next.m = n.getUTCMonth() + 1; next.d = n.getUTCDate(); }
    t[key] = zonedToEpoch(next, minutes, zone);
    prev = Math.max(prev, minutes);
  }
  const imsakMin = parseClock(item.imsak);
  const fajrMin = parseClock(item.fajr);
  t.imsak = imsakMin != null && imsakMin !== fajrMin ? zonedToEpoch(date, imsakMin, zone) : null;
  t.ramadanDay = ramadanDay(item.hijri_date, adjust);
  t.date = date;
  return t;
}

/** The next of the five prayers after now (today's, else tomorrow's Fajr). */
export function nextMoment(now, today, tomorrow) {
  for (const day of [today, tomorrow]) {
    if (!day) continue;
    for (const key of FIVE) if (day[key] > now) return { key, time: day[key], iftar: day.ramadanDay != null && key === "maghrib", ramadanDay: day.ramadanDay };
  }
  return null;
}

export function glanceCard({ now, zone, mosque, today, tomorrow, use24Hour = false }) {
  const next = nextMoment(now, today, tomorrow);
  if (!next) return { kind: "empty", eyebrow: "MuslimSalat", heading: "No times yet", body: "Open MuslimSalat on your phone once to choose a place." };
  const name = next.iftar ? "Iftar" : NAMES[next.key];
  const min = minutesUntil(next.time, now);
  return {
    kind: "next", eyebrow: next.ramadanDay != null ? `Ramadan ${next.ramadanDay}` : "Next prayer", prayer: name,
    time: clockText(next.time, zone, use24Hour), minutes: min, countdown: countdownText(min),
    clock: `${Math.floor(min / 60)}:${String(min % 60).padStart(2, "0")}`,
    heading: `${name} ${clockText(next.time, zone, use24Hour)}`, footnote: (next.iftar ? "Maghrib · " : "") + `Times: ${mosque}`,
  };
}

export function todayCard({ now, zone, place, mosque, today, tomorrow, qibla = null, use24Hour = false, friday = false }) {
  if (!today) return { kind: "empty", eyebrow: "MuslimSalat", heading: "No times yet", body: "Open MuslimSalat on your phone once to choose a place." };
  const next = nextMoment(now, today, tomorrow);
  const rows = [];
  const state = (key, ms) => (next && next.key === key && next.time === ms ? "next" : ms <= now ? "past" : "upcoming");
  if (today.ramadanDay != null && today.imsak != null) rows.push({ label: "Imsak", note: "stop eating soon", time: clockText(today.imsak, zone, use24Hour), state: today.imsak <= now ? "past" : "upcoming" });
  for (const key of ALL) {
    let label = NAMES[key], note = null;
    if (key === "fajr" && today.ramadanDay != null) note = "suhoor ends";
    if (key === "dhuhr" && friday) label = "Jumu'ah";
    if (key === "maghrib" && today.ramadanDay != null) label = "Iftar — Maghrib";
    rows.push({ label, note, time: clockText(today[key], zone, use24Hour), state: state(key, today[key]) });
  }
  const footnotes = [];
  if (qibla != null) footnotes.push(`Qibla ${Math.round(qibla)}° from north`);
  footnotes.push(`Times: ${mosque}`);
  return { kind: "today", eyebrow: today.ramadanDay != null ? `Ramadan ${today.ramadanDay} · ${place}` : `Today · ${place}`, rows, footnotes };
}

/** "Asr at 1:37" etc. for the offline status line. */
export function isFriday(now, zone) {
  return new Intl.DateTimeFormat("en-US", { timeZone: zone, weekday: "short" }).format(new Date(now)) === "Fri";
}
