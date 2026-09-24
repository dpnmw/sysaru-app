import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { trustHTML } from "@ember/template";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { escapeExpression } from "discourse/lib/utilities";
import { i18n } from "discourse-i18n";

const W = 460;
const H = 190;
const PAD = { left: 38, right: 8, top: 10, bottom: 24 };

const PUSH_TYPES = [
  "replies",
  "mentions",
  "messages",
  "likes",
  "chat",
  "rooms",
  "other",
];

function pushLabel(key) {
  return PUSH_TYPES.includes(key)
    ? i18n(`sysaru_app.admin.analytics.push.types.${key}`)
    : key;
}

function featureLabel(key) {
  return i18n(`sysaru_app.admin.analytics.engagement.features.${key}`);
}

function axisLabel(ago) {
  return escapeExpression(
    ago === 0
      ? i18n("sysaru_app.admin.analytics.chart.today")
      : i18n("sysaru_app.admin.analytics.chart.days_ago", { count: ago })
  );
}

// Rounds the axis top so the four gridlines land on whole, readable steps.
function niceMax(value) {
  const v = Math.max(value, 4);
  const raw = v / 4;
  const p = Math.pow(10, Math.floor(Math.log10(raw)));
  const m = raw / p;
  const step = (m <= 1 ? 1 : m <= 2 ? 2 : m <= 2.5 ? 2.5 : m <= 5 ? 5 : 10) * p;
  return step * 4;
}

function axisFrame(max, count) {
  const w = W - PAD.left - PAD.right;
  const h = H - PAD.top - PAD.bottom;
  let out = "";
  for (let k = 0; k <= 4; k++) {
    const y = PAD.top + h - (h * k) / 4;
    const label = Math.round((max * k) / 4).toLocaleString();
    out += `<line class="sa-an-grid" x1="${PAD.left}" x2="${W - PAD.right}" y1="${y}" y2="${y}"/>`;
    out += `<text x="${PAD.left - 6}" y="${y + 3}" text-anchor="end">${label}</text>`;
  }
  const marks = [0, Math.floor((count - 1) / 2), count - 1];
  [...new Set(marks)].forEach((i) => {
    const x = PAD.left + (count === 1 ? 0 : (w * i) / (count - 1));
    const ago = count - 1 - i;
    const anchor = i === 0 ? "start" : i === count - 1 ? "end" : "middle";
    out += `<text x="${x}" y="${H - 6}" text-anchor="${anchor}">${axisLabel(ago)}</text>`;
  });
  return { out, w, h };
}

function lineChart(series) {
  const count = series.length;
  const known = series.filter((v) => typeof v === "number");
  const max = niceMax(known.length ? Math.max(...known) : 4);
  const { out, w, h } = axisFrame(max, count);
  const point = (v, i) => [
    PAD.left + (count === 1 ? 0 : (w * i) / (count - 1)),
    PAD.top + h - (h * v) / max,
  ];

  // Days before the snapshot job ran have no value, so the line breaks
  // there instead of dropping to zero.
  let path = "";
  let area = "";
  let run = [];
  const flush = () => {
    if (!run.length) {
      return;
    }
    const d = run
      .map((p, j) => `${j ? "L" : "M"}${p[0].toFixed(1)} ${p[1].toFixed(1)}`)
      .join(" ");
    path += d + " ";
    area += `${d} L${run[run.length - 1][0].toFixed(1)} ${PAD.top + h} L${run[0][0].toFixed(1)} ${PAD.top + h} Z `;
    run = [];
  };
  series.forEach((v, i) => {
    if (typeof v === "number") {
      run.push(point(v, i));
    } else {
      flush();
    }
  });
  flush();

  let last = "";
  for (let i = count - 1; i >= 0; i--) {
    if (typeof series[i] === "number") {
      const [x, y] = point(series[i], i);
      last = `<circle class="sa-an-dot" cx="${x}" cy="${y}" r="3.5"/>`;
      break;
    }
  }

  return trustHTML(
    `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${escapeExpression(i18n("sysaru_app.admin.analytics.growth.active_per_day"))}">${out}` +
      `<path class="sa-an-area" d="${area}"/><path class="sa-an-line" d="${path}"/>${last}</svg>`
  );
}

function barChart(series) {
  const count = series.length;
  const max = niceMax(Math.max(...series, 0));
  const { out, w, h } = axisFrame(max, count);
  const bw = Math.max(1.5, (w / count) * 0.62);
  let bars = "";
  series.forEach((v, i) => {
    const cx = PAD.left + (count === 1 ? 0 : (w * i) / (count - 1));
    const bh = (h * v) / max;
    const x = Math.min(Math.max(cx - bw / 2, PAD.left), PAD.left + w - bw);
    const cls = i === count - 1 ? "sa-an-bar sa-an-bar--today" : "sa-an-bar";
    bars += `<rect class="${cls}" x="${x.toFixed(1)}" y="${(PAD.top + h - bh).toFixed(1)}" width="${bw.toFixed(1)}" height="${bh.toFixed(1)}" rx="1.5"/>`;
  });
  return trustHTML(
    `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${escapeExpression(i18n("sysaru_app.admin.analytics.growth.signins_per_day"))}">${out}${bars}</svg>`
  );
}

function ringDash(percent) {
  const c = 2 * Math.PI * 38;
  const filled = (Math.max(0, Math.min(100, percent || 0)) / 100) * c;
  return `${filled.toFixed(1)} ${c.toFixed(1)}`;
}

function rows(entries, labelFor) {
  const max = Math.max(...entries.map((e) => e[1]), 0);
  return entries.map(([key, value]) => ({
    label: labelFor(key),
    value,
    style: trustHTML(
      `width: ${max > 0 ? ((value / max) * 100).toFixed(1) : 0}%`
    ),
  }));
}

export default class SaAnalyticsController extends Controller {
  @tracked isLoading = false;
  ranges = [7, 30, 90];
  @tracked _report = null;

  get report() {
    return this._report ?? this.model ?? {};
  }

  resetState() {
    this._report = null;
  }

  get days() {
    return this.report.days ?? 30;
  }

  get glance() {
    return this.report.glance ?? {};
  }

  get growth() {
    return this.report.growth ?? {};
  }

  get push() {
    return this.report.push ?? {};
  }

  get engagement() {
    return this.report.engagement ?? {};
  }

  get landing() {
    return this.report.landing ?? { installed: false };
  }

  // Counters only exist from the day this version was installed. Say so when
  // the chosen range reaches back before that.
  get trackingNote() {
    const since = this.report.tracking_since;
    const first = this.report.dates?.[0];
    if (!since) {
      return i18n("sysaru_app.admin.analytics.tracking_starts_today");
    }
    if (first && since > first) {
      return i18n("sysaru_app.admin.analytics.tracking_started_on", {
        date: since,
      });
    }
    return null;
  }

  get todayDelta() {
    const before = this.glance.active_today_last_week;
    if (typeof before !== "number" || before <= 0) {
      return null;
    }
    const pct = Math.round(
      ((this.glance.active_today - before) / before) * 100
    );
    return { text: `${pct >= 0 ? "+" : ""}${pct}%`, up: pct >= 0 };
  }

  get hasActiveHistory() {
    return (this.growth.active_series ?? []).some((v) => typeof v === "number");
  }

  get activeChart() {
    return lineChart(this.growth.active_series ?? []);
  }

  get signInChart() {
    return barChart(this.growth.sign_in_series ?? []);
  }

  get devices() {
    const d = this.push.devices ?? {};
    const total = (d.ios || 0) + (d.android || 0) + (d.macos || 0);
    const width = (n) =>
      trustHTML(`width: ${total ? ((n / total) * 100).toFixed(1) : 0}%`);
    return {
      total,
      ios: d.ios || 0,
      android: d.android || 0,
      macos: d.macos || 0,
      iosStyle: width(d.ios || 0),
      androidStyle: width(d.android || 0),
      macosStyle: width(d.macos || 0),
    };
  }

  get reachDash() {
    return ringDash(this.push.reach?.percent);
  }

  get pushRows() {
    const byType = this.push.by_type ?? {};
    const entries = Object.entries(byType)
      .filter(([, v]) => v > 0)
      .sort((a, b) => b[1] - a[1]);
    return rows(entries, pushLabel);
  }

  get postsDash() {
    return ringDash(this.engagement.posts_percent);
  }

  get featureRows() {
    const f = this.engagement.features ?? {};
    return rows(
      [
        ["hot_topics", f.hot_topics || 0],
        ["watch_mode_sync", f.watch_mode_sync || 0],
      ],
      featureLabel
    );
  }

  @action
  async setRange(days) {
    if (days === this.days || this.isLoading) {
      return;
    }
    this.isLoading = true;
    try {
      this._report = await ajax("/admin/plugins/sysaru-app/analytics.json", {
        data: { days },
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.isLoading = false;
    }
  }
}
