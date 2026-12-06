import { API_BASE, API_KEY } from "./config.js";
import { buildDay, glanceCard, todayCard, isFriday } from "./core.js";

const app = document.getElementById("app");
const store = {
  get: (k) => { try { return JSON.parse(localStorage.getItem(k)); } catch { return null; } },
  set: (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch { /* storage full or blocked */ } },
};
let view = "glance";
let state = { response: store.get("ms.month"), place: store.get("ms.place") };

function esc(text) { return String(text ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]); }

async function api(path) {
  const url = `${API_BASE}${path}`;
  try {
    return await (await fetch(url, { headers: { "X-API-Key": API_KEY } })).json();
  } catch {
    // A page hosted on another origin cannot send the header; the gateway also accepts ?key=.
    return await (await fetch(`${url}${url.includes("?") ? "&" : "?"}key=${API_KEY}`)).json();
  }
}

function position() {
  return new Promise((resolve) => {
    if (!navigator.geolocation) return resolve(null);
    navigator.geolocation.getCurrentPosition(
      (p) => resolve(`${p.coords.latitude.toFixed(4)},${p.coords.longitude.toFixed(4)}`), () => resolve(null), { timeout: 8000 });
  });
}

/** Local mosque matching: no method and no asr are ever sent. */
async function refresh() {
  const place = (await position()) ?? state.place;
  if (!place) return;
  const data = await api(`/${encodeURIComponent(place)}/monthly.json?ramadan=1`);
  if (data?.status_valid === 1 && Array.isArray(data.items)) {
    state = { response: data, place };
    store.set("ms.month", data);
    store.set("ms.place", place);
  }
}

function context() {
  const r = state.response;
  if (!r) return null;
  const zone = r.timezone_name;
  const now = Date.now();
  const days = r.items.map((i) => buildDay(i, zone)).filter(Boolean);
  const index = days.findIndex((d) => sameDay(d, now, zone));
  const today = index >= 0 ? days[index] : null;
  const tomorrow = index >= 0 ? days[index + 1] ?? null : null;
  const mosque = r.prayer_method_name;
  const place = [r.city, r.country].filter(Boolean).join(", ") || state.place;
  return { now, zone, mosque, place, today, tomorrow, qibla: Number(r.qibla_direction) || null, friday: isFriday(now, zone) };
}

function sameDay(day, now, zone) {
  const d = new Intl.DateTimeFormat("en-CA", { timeZone: zone, year: "numeric", month: "numeric", day: "numeric" }).formatToParts(new Date(now))
    .reduce((o, p) => ({ ...o, [p.type]: Number(p.value) }), {});
  return day.date.y === d.year && day.date.m === d.month && day.date.d === d.day;
}

function render() {
  const c = context();
  if (!c) { app.innerHTML = `<div class="eyebrow">MuslimSalat</div><div class="big" style="font-size:12vmin">No times yet</div><div class="sub">Allow location, or open MuslimSalat on your phone once to choose a place.</div>`; return; }
  if (view === "today") {
    const card = todayCard(c);
    app.innerHTML = `<div class="eyebrow">${esc(card.eyebrow)}</div>` +
      (card.rows ?? []).map((r) => `<div class="row ${r.state}"><span>${esc(r.label)}${r.note ? `<small>${esc(r.note)}</small>` : ""}</span><span>${esc(r.time)}</span></div>`).join("") +
      (card.footnotes ?? []).map((f) => `<div class="note">${esc(f)}</div>`).join("") +
      `<nav><button id="go">Next prayer</button></nav>`;
    document.getElementById("go").onclick = () => { view = "glance"; render(); };
  } else {
    const card = glanceCard(c);
    app.innerHTML = card.kind === "empty"
      ? `<div class="eyebrow">${esc(card.eyebrow)}</div><div class="sub">${esc(card.body)}</div>`
      : `<div class="eyebrow">${esc(card.eyebrow)} · ${esc(card.prayer)}</div><div class="big" aria-label="${esc(card.countdown)}">${esc(card.minutes < 60 ? card.minutes + ' min' : card.clock)}</div>` +
        `<div class="sub">at ${esc(card.time)}</div><div class="note">${esc(card.footnote)}</div><nav><button id="go">Today</button></nav>`;
    document.getElementById("go")?.addEventListener("click", () => { view = "today"; render(); });
  }
  document.querySelector("button")?.focus();
}

render();
refresh().then(render);
setInterval(render, 30000);

if ("serviceWorker" in navigator) navigator.serviceWorker.register("sw.js").catch(() => {});
