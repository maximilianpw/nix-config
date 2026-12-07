// Turns `cliproxyapi-util quota --json` into the lines the TUI draws, in the
// layout OpenCode Quota used: a sidebar panel with one bar per limit window and
// a status line under the message box. The CLI owns authentication and pool
// aggregation; missing usage is shown as unknown, never as zero.

const FAMILIES = {
  codex: "Codex",
  claude: "Claude",
  grok: "Grok",
};
const STATUSES = new Set(["available", "unavailable", "unknown"]);

/** Bars turn yellow below this percent left, and red below `LOW_BELOW`. */
const WARNING_BELOW = 50;
const LOW_BELOW = 20;
const LABEL_WIDTH = 8;
const SIDEBAR_BAR_MOST = 20;
const STATUS_BAR_WIDTH = 5;
const STATUS_LEVELS = ["full", "bar", "reset", "numbers"];
const SEPARATOR = " · ";

function isRecord(value) {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function isPercent(value) {
  return typeof value === "number" && Number.isFinite(value) && value >= 0 && value <= 100;
}

function parseWindow(value) {
  if (!isRecord(value) || typeof value.label !== "string" || value.label === ""
    || !isPercent(value.usedPercent)
    || (value.resetAtMs != null && !(Number.isFinite(value.resetAtMs) && value.resetAtMs > 0))) {
    throw new Error("Invalid quota window");
  }
  return { label: value.label, left: 100 - value.usedPercent, resetAtMs: value.resetAtMs ?? null };
}

function parseFamily(row) {
  if (!isRecord(row) || !Object.hasOwn(FAMILIES, row.family) || !STATUSES.has(row.status)
    || !Number.isInteger(row.readyAccounts) || row.readyAccounts < 0
    || !Number.isInteger(row.totalAccounts) || row.totalAccounts < row.readyAccounts
    || (row.usedPercent != null && !isPercent(row.usedPercent))
    || (row.windows !== undefined && !Array.isArray(row.windows))) {
    throw new Error("Invalid quota family");
  }
  // CLIs before per-window reporting give only the most-used window's percent.
  const windows = row.windows !== undefined
    ? row.windows.map(parseWindow)
    : row.usedPercent == null ? [] : [{ label: "usage", left: 100 - row.usedPercent, resetAtMs: null }];
  return {
    id: row.family,
    name: FAMILIES[row.family],
    status: row.status,
    ready: row.readyAccounts,
    total: row.totalAccounts,
    windows,
  };
}

/** The providers of a `version: 1` report, in the CLI's order. Throws on any other shape. */
export function parseReport(value) {
  if (!isRecord(value) || value.version !== 1 || !Array.isArray(value.families)) {
    throw new Error("Unsupported quota response");
  }
  return value.families.map(parseFamily);
}

/** "good", "warning" or "low" for a percent left. */
export function levelOf(left) {
  const rounded = Math.round(left);
  return rounded < LOW_BELOW ? "low" : rounded < WARNING_BELOW ? "warning" : "good";
}

/**
 * OpenCode Quota's "smart" reset time: days with one decimal from a day ("4.5d"), whole hours
 * from 12 hours ("23h"), else hours and minutes ("11h 35m"); "now" once passed.
 */
export function formatDuration(ms) {
  if (!(ms > 0)) return "now";
  const minutes = Math.ceil(ms / 60_000);
  if (minutes >= 720) {
    const hours = Math.round(minutes / 60);
    return hours < 24 ? `${hours}h` : `${(Math.round(minutes / 144) / 10).toFixed(1)}d`;
  }
  const hours = Math.floor(minutes / 60);
  const rest = minutes % 60;
  return [hours && `${hours}h`, rest && `${rest}m`].filter(Boolean).join(" ");
}

function resetText(window, nowMs) {
  return window.resetAtMs === null ? "" : formatDuration(window.resetAtMs - nowMs);
}

function percentText(left) {
  return `${Math.round(left)}%`;
}

function fit(text, width) {
  if (width <= 0) return "";
  const chars = [...text];
  const cut = chars.length > width ? `${chars.slice(0, width - 1).join("").trimEnd()}…` : text;
  return cut.padEnd(width);
}

function textOf(segments) {
  return segments.map((segment) => segment.text).join("");
}

function columnsOf(segments) {
  return [...textOf(segments)].length;
}

/** Cuts segments to `width` columns, ending in "…" when cut. */
function clip(segments, width) {
  if (columnsOf(segments) <= width) return segments;
  const out = [];
  let room = Math.max(0, width - 1);
  for (const segment of segments) {
    if (room <= 0) break;
    const chars = [...segment.text];
    out.push({ ...segment, text: chars.slice(0, room).join("") });
    room -= Math.min(room, chars.length);
  }
  return width > 0 ? [...out, { text: "…", role: "muted" }] : out;
}

function barSegments(left, width) {
  if (width <= 0) return [];
  const filled = Math.round((Math.max(0, Math.min(100, left)) / 100) * width);
  return [
    { text: "█".repeat(filled), role: "bar", left },
    { text: "░".repeat(width - filled), role: "empty" },
  ].filter((segment) => segment.text !== "");
}

function stateText(provider) {
  if (provider.status === "unknown") return "check failed";
  if (provider.status === "unavailable" && provider.total === 0) return "no accounts";
  if (provider.status === "unavailable") return "no ready account";
  return provider.windows.length === 0 ? "usage unknown" : undefined;
}

function titleLine(provider, width) {
  const state = stateText(provider);
  return clip([
    { text: provider.name, role: "provider", bold: true },
    ...(provider.total > 0 ? [{ text: ` (${provider.ready}/${provider.total} ready)`, role: "account" }] : []),
    ...(state ? [{ text: `  ${state}`, role: provider.status === "available" ? "muted" : "error" }] : []),
  ], width);
}

/** The window that runs out first: the least left. */
function tightest(provider) {
  return provider.windows.reduce((least, window) => (least && least.left <= window.left ? least : window), undefined);
}

/** The panel's title line; clicking it folds the panel. */
export function sidebarTitle(providers, open) {
  if (open) return "▼ Quota left";
  const errors = providers.filter((provider) => provider.status !== "available").length;
  const count = `${providers.length} ${providers.length === 1 ? "provider" : "providers"}`;
  return `▶ Quota (${count}${errors ? `, ${errors} ${errors === 1 ? "error" : "errors"}` : ""})`;
}

/**
 * The sidebar panel below its title. Open: each provider's name and ready accounts, then one
 * row per window, "5h ████░░ 73% 2h 10m", sharing one bar column. Folded: one line per provider
 * with its tightest window.
 */
export function sidebarLines(providers, { nowMs, width, open }) {
  if (!open) {
    const nameWidth = Math.max(0, ...providers.map((provider) => provider.name.length));
    return providers.map((provider) => {
      const window = tightest(provider);
      const name = { text: ` ${provider.name.padEnd(nameWidth)} `, role: "label" };
      if (!window) return clip([name, { text: stateText(provider) ?? "", role: "error" }], width);
      const reset = resetText(window, nowMs);
      return clip([
        name,
        { text: percentText(window.left).padStart(4), role: "percent", left: window.left },
        ...(reset ? [{ text: ` ${reset}`, role: "reset" }] : []),
      ], width);
    });
  }
  const windows = providers.flatMap((provider) => provider.windows);
  const nameWidth = Math.min(LABEL_WIDTH, Math.max(0, ...windows.map((window) => window.label.length)));
  const resetWidth = 1 + Math.max(0, ...windows.map((window) => resetText(window, nowMs).length));
  const barColumn = 1 + nameWidth + 1;
  const barWidth = Math.max(0, Math.min(SIDEBAR_BAR_MOST, width - barColumn - 5 - resetWidth));
  const lines = [];
  providers.forEach((provider, index) => {
    if (index > 0) lines.push([]);
    lines.push(titleLine(provider, width));
    for (const window of provider.windows) {
      lines.push(clip([
        { text: ` ${fit(window.label, nameWidth)} `, role: "label" },
        ...barSegments(window.left, barWidth),
        { text: percentText(window.left).padStart(5), role: "percent", left: window.left },
        { text: resetText(window, nowMs).padStart(resetWidth), role: "reset" },
      ], width));
    }
  });
  return lines;
}

function statusSegment(provider, level, nowMs) {
  const name = { text: provider.name, role: "statusName" };
  const window = tightest(provider);
  if (!window) return [name, { text: ` ${stateText(provider) ?? ""}`, role: "error" }];
  const reset = level === "full" || level === "reset" ? resetText(window, nowMs) : "";
  return [
    name,
    ...(level === "full" || level === "bar" ? [{ text: " ", role: "separator" }, ...barSegments(window.left, STATUS_BAR_WIDTH)] : []),
    { text: ` ${percentText(window.left)}`, role: "percent", left: window.left },
    ...(reset ? [{ text: ` ${reset}`, role: "reset" }] : []),
  ];
}

function joined(parts) {
  return parts.flatMap((part, index) => (index === 0 ? part : [{ text: SEPARATOR, role: "separator" }, ...part]));
}

/**
 * The status line: every provider's tightest window at the most detail that fits `room`
 * columns ("Codex ████░ 73% 2h 10m", then without the reset time, without the bar, and the
 * percent alone). When even that is too wide, the providers that fit and "+N".
 */
export function statusLine(providers, { nowMs, room }) {
  for (const level of STATUS_LEVELS) {
    const line = joined(providers.map((provider) => statusSegment(provider, level, nowMs)));
    if (columnsOf(line) <= room) return line;
  }
  const parts = providers.map((provider) => statusSegment(provider, "numbers", nowMs));
  for (let shown = parts.length - 1; shown > 0; shown--) {
    const line = [...joined(parts.slice(0, shown)), { text: ` +${parts.length - shown}`, role: "arrows" }];
    if (columnsOf(line) <= room) return line;
  }
  return clip(joined(parts), room);
}

export { textOf as lineText };
