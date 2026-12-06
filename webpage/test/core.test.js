import test from "node:test";
import assert from "node:assert/strict";
import { parseClock, parseDate, zonedToEpoch, clockText, countdownText, minutesUntil, ramadanDay, buildDay, nextMoment, glanceCard, todayCard, isFriday } from "../core.js";

const LONDON = "Europe/London", JAKARTA = "Asia/Jakarta";
const at = (date, min, zone = LONDON) => zonedToEpoch(parseDate(date), parseClock(min), zone);
const REGENTS = "Regent's Park Mosque (London Central Mosque)";

// Live API answers, 6 December 2026 and Ramadan 12 (19 February 2027).
const lon = { date_for: "2026-12-6", fajr: "6:05 am", shurooq: "7:47 am", dhuhr: "11:57 am", asr: "1:37 pm", maghrib: "3:55 pm", isha: "5:33 pm", hijri_date: "1448-06-26", imsak: "6:05 am" };
const lonR = { date_for: "2027-2-19", fajr: "5:27 am", shurooq: "7:04 am", dhuhr: "12:19 pm", asr: "2:53 pm", maghrib: "5:25 pm", isha: "6:54 pm", hijri_date: "1448-09-12", imsak: "5:27 am" };
const jakR = { date_for: "2027-2-19", fajr: "4:41 am", shurooq: "5:55 am", dhuhr: "12:10 pm", asr: "3:20 pm", maghrib: "6:18 pm", isha: "7:28 pm", hijri_date: "1448-09-12", imsak: "4:31 am" };

test("clock and date parsing", () => {
  assert.equal(parseClock("6:05 am"), 365);
  assert.equal(parseClock("12:00 am"), 0);
  assert.equal(parseClock("12:30 pm"), 750);
  assert.equal(parseClock("1:19 am"), 79);
  assert.equal(parseClock("25:00"), null);
  assert.equal(parseClock("soon"), null);
  assert.deepEqual(parseDate("2026-12-6"), { y: 2026, m: 12, d: 6 });
  assert.equal(parseDate("6 Dec"), null);
});

test("times are read at the place, not on the device", () => {
  const ms = at("2026-12-6", "1:37 pm", LONDON);
  assert.equal(clockText(ms, LONDON), "1:37 pm");
  assert.equal(clockText(ms, JAKARTA), "8:37 pm");
  assert.equal(clockText(ms, LONDON, true), "13:37");
  assert.equal(clockText(at("2026-12-6", "12:05 am"), LONDON), "12:05 am");
  assert.equal(at("2026-6-21", "12:00 pm", LONDON), Date.UTC(2026, 5, 21, 11, 0), "London in summer is UTC+1");
  assert.equal(at("2026-3-29", "3:00 am", LONDON), Date.UTC(2026, 2, 29, 2, 0), "clocks went forward that night");
});

test("countdown text rounds up", () => {
  assert.equal(countdownText(42), "in 42 min");
  assert.equal(countdownText(65), "in 1 h 05 min");
  assert.equal(countdownText(120), "in 2 h");
  assert.equal(minutesUntil(1000 + 30000, 1000), 1);
  assert.equal(minutesUntil(1000 + 61000, 1000), 2);
});

test("Ramadan day from the Hijri date with the user's adjustment", () => {
  assert.equal(ramadanDay("1448-09-12"), 12);
  assert.equal(ramadanDay("1448-06-26"), null);
  assert.equal(ramadanDay("1448-08-30", 1), 1, "one day later is the 1st of Ramadan");
  assert.equal(ramadanDay("1448-09-01", -1), null);
  assert.equal(ramadanDay("nonsense"), null);
});

test("Imsak equal to Fajr is no separate Imsak; Isha after midnight moves to the next day", () => {
  assert.equal(buildDay(lonR, LONDON).imsak, null);
  assert.equal(buildDay(jakR, JAKARTA).imsak, at("2027-2-19", "4:31 am", JAKARTA));
  const oslo = { date_for: "2026-6-21", fajr: "2:00 am", shurooq: "3:54 am", dhuhr: "1:20 pm", asr: "6:30 pm", maghrib: "10:42 pm", isha: "1:19 am", hijri_date: "1448-01-06", imsak: "2:00 am" };
  const day = buildDay(oslo, "Europe/Oslo");
  assert.ok(day.isha > day.maghrib, "1:19 am is the next morning");
  assert.equal(buildDay({ ...lon, fajr: "garbage" }, LONDON), null);
});

test("glance card: next prayer, countdown and mosque", () => {
  const today = buildDay(lon, LONDON);
  const card = glanceCard({ now: at("2026-12-6", "12:55 pm"), zone: LONDON, mosque: REGENTS, today });
  assert.equal(card.heading, "Asr 1:37 pm");
  assert.equal(card.countdown, "in 42 min");
  assert.equal(card.clock, "0:42");
  assert.equal(card.footnote, `Times: ${REGENTS}`);
  assert.equal(card.eyebrow, "Next prayer");
});

test("after Isha the card shows tomorrow's Fajr, and with nothing saved it asks for the phone", () => {
  const today = buildDay(lon, LONDON);
  const tomorrow = buildDay({ ...lon, date_for: "2026-12-7", fajr: "6:07 am" }, LONDON);
  const card = glanceCard({ now: at("2026-12-6", "6:00 pm"), zone: LONDON, mosque: REGENTS, today, tomorrow });
  assert.equal(card.heading, "Fajr 6:07 am");
  assert.equal(card.countdown, "in 12 h 07 min");
  assert.equal(glanceCard({ now: at("2026-12-6", "6:00 pm"), zone: LONDON, mosque: REGENTS, today }).kind, "empty");
  assert.equal(glanceCard({ now: 0, zone: LONDON, mosque: REGENTS, today: null }).kind, "empty");
});

test("Ramadan glance names Iftar and the day", () => {
  const today = buildDay(lonR, LONDON);
  const card = glanceCard({ now: at("2027-2-19", "4:20 pm"), zone: LONDON, mosque: REGENTS, today });
  assert.equal(card.eyebrow, "Ramadan 12");
  assert.equal(card.heading, "Iftar 5:25 pm");
  assert.equal(card.countdown, "in 1 h 05 min");
  assert.equal(card.footnote, `Maghrib · Times: ${REGENTS}`);
});

test("today card marks past and next, Qibla and Jumu'ah", () => {
  const today = buildDay(lon, LONDON);
  const card = todayCard({ now: at("2026-12-6", "12:55 pm"), zone: LONDON, place: "London", mosque: REGENTS, today, qibla: 118.99 });
  assert.deepEqual(card.rows.map((r) => r.state), ["past", "past", "past", "next", "upcoming", "upcoming"]);
  assert.equal(card.footnotes[0], "Qibla 119° from north");
  assert.equal(card.eyebrow, "Today · London");
  const fri = todayCard({ now: at("2026-12-4", "10:00 am"), zone: LONDON, place: "London", mosque: REGENTS, today: buildDay({ ...lon, date_for: "2026-12-4" }, LONDON), friday: true });
  assert.equal(fri.rows[2].label, "Jumu'ah");
  assert.equal(isFriday(at("2026-12-4", "10:00 am"), LONDON), true);
  assert.equal(isFriday(at("2026-12-6", "10:00 am"), LONDON), false);
});

test("Jakarta Ramadan shows Imsak and Fajr; London does not add an Imsak row", () => {
  const jak = todayCard({ now: at("2027-2-19", "4:00 pm", JAKARTA), zone: JAKARTA, place: "Jakarta", mosque: "Kemenag Indonesia", today: buildDay(jakR, JAKARTA) });
  assert.equal(jak.eyebrow, "Ramadan 12 · Jakarta");
  assert.deepEqual(jak.rows[0], { label: "Imsak", note: "stop eating soon", time: "4:31 am", state: "past" });
  assert.equal(jak.rows.find((r) => r.state === "next").label, "Iftar — Maghrib");
  const l = todayCard({ now: at("2027-2-19", "10:00 am"), zone: LONDON, place: "London", mosque: REGENTS, today: buildDay(lonR, LONDON) });
  assert.ok(!l.rows.some((r) => r.label === "Imsak"));
  assert.equal(l.rows[0].note, "suhoor ends");
});

test("nextMoment skips sunrise", () => {
  const today = buildDay(lon, LONDON);
  assert.equal(nextMoment(at("2026-12-6", "7:00 am"), today, null).key, "dhuhr");
});
