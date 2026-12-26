import { describe, expect, test } from "bun:test";
import { formatDuration, levelOf, lineText, parseReport, sidebarLines, sidebarTitle, statusLine } from "./quota.js";

const NOW = 1_800_000_000_000;
const HOUR = 3_600_000;

const report = {
  version: 1,
  families: [
    {
      family: "codex", status: "available", usedPercent: 40, readyAccounts: 1, totalAccounts: 2,
      windows: [
        { label: "5h", usedPercent: 10, resetAtMs: NOW + 2 * HOUR + 10 * 60_000 },
        { label: "7d", usedPercent: 40, resetAtMs: NOW + 108 * HOUR },
      ],
    },
    {
      family: "claude", status: "available", usedPercent: 85, readyAccounts: 2, totalAccounts: 2,
      windows: [{ label: "7d", usedPercent: 85, resetAtMs: null }],
    },
    { family: "grok", status: "unknown", usedPercent: null, readyAccounts: 0, totalAccounts: 0, windows: [] },
  ],
};

const texts = (lines) => lines.map(lineText);

describe("parseReport", () => {
  test("keeps every window as percent left", () => {
    const [codex] = parseReport(report);
    expect(codex).toEqual({
      id: "codex", name: "Codex", status: "available", ready: 1, total: 2,
      windows: [
        { label: "5h", left: 90, resetAtMs: NOW + 2 * HOUR + 10 * 60_000 },
        { label: "7d", left: 60, resetAtMs: NOW + 108 * HOUR },
      ],
    });
  });

  test("reads a CLI without windows as one window, and unknown usage as none", () => {
    const providers = parseReport({ version: 1, families: [
      { family: "codex", status: "available", usedPercent: 30, readyAccounts: 1, totalAccounts: 1 },
      { family: "claude", status: "available", readyAccounts: 1, totalAccounts: 1 },
    ] });
    expect(providers.map((provider) => provider.windows)).toEqual([[{ label: "usage", left: 70, resetAtMs: null }], []]);
  });

  test("rejects other versions and invalid values", () => {
    expect(() => parseReport({ version: 2, families: [] })).toThrow();
    expect(() => parseReport({ version: 1, families: [
      { family: "grok", status: "available", usedPercent: 101, readyAccounts: 1, totalAccounts: 1 },
    ] })).toThrow();
    expect(() => parseReport({ version: 1, families: [
      { family: "grok", status: "available", usedPercent: 1, readyAccounts: 1, totalAccounts: 1, windows: [{ label: "5h", usedPercent: -1 }] },
    ] })).toThrow();
  });
});

test("reset times and bar levels follow OpenCode Quota", () => {
  expect([0, 59_000, 2 * HOUR + 10 * 60_000, 12 * HOUR, 23.4 * HOUR, 108 * HOUR].map(formatDuration))
    .toEqual(["now", "1m", "2h 10m", "12h", "23h", "4.5d"]);
  expect([100, 50, 49.6, 49, 20, 19].map(levelOf)).toEqual(["good", "good", "good", "warning", "warning", "low"]);
});

describe("sidebar", () => {
  test("shows each window on a shared bar column", () => {
    const lines = sidebarLines(parseReport(report), { nowMs: NOW, width: 36, open: true });
    expect(texts(lines)).toEqual([
      "Codex (1/2 ready)",
      " 5h ██████████████████░░  90% 2h 10m",
      " 7d ████████████░░░░░░░░  60%   4.5d",
      "",
      "Claude (2/2 ready)",
      " 7d ███░░░░░░░░░░░░░░░░░  15%       ",
      "",
      "Grok  check failed",
    ]);
    expect(lines[1].find((segment) => segment.role === "bar")?.left).toBe(90);
  });

  test("narrows the bar to the panel and cuts what still does not fit", () => {
    const lines = texts(sidebarLines(parseReport(report), { nowMs: NOW, width: 22, open: true }));
    expect(lines[1]).toBe(" 5h █████░  90% 2h 10m");
    expect(texts(sidebarLines(parseReport(report), { nowMs: NOW, width: 10, open: true }))[0]).toBe("Codex (1/…");
  });

  test("folds to the tightest window per provider", () => {
    const providers = parseReport(report);
    expect(sidebarTitle(providers, true)).toBe("▼ Quota left");
    expect(sidebarTitle(providers, false)).toBe("▶ Quota (3 providers, 1 error)");
    expect(texts(sidebarLines(providers, { nowMs: NOW, width: 36, open: false }))).toEqual([
      " Codex   60% 4.5d",
      " Claude  15%",
      " Grok   check failed",
    ]);
  });
});

describe("status line", () => {
  const providers = parseReport(report);

  test("uses the most detail that fits", () => {
    const at = (room) => lineText(statusLine(providers, { nowMs: NOW, room }));
    expect(at(200)).toBe("Codex ███░░ 60% 4.5d · Claude █░░░░ 15% · Grok check failed");
    expect(at(55)).toBe("Codex ███░░ 60% · Claude █░░░░ 15% · Grok check failed");
    expect(at(48)).toBe("Codex 60% 4.5d · Claude 15% · Grok check failed");
    expect(at(43)).toBe("Codex 60% · Claude 15% · Grok check failed");
  });

  test("drops trailing providers, then cuts", () => {
    expect(lineText(statusLine(providers, { nowMs: NOW, room: 25 }))).toBe("Codex 60% · Claude 15% +1");
    expect(lineText(statusLine(providers, { nowMs: NOW, room: 8 }))).toBe("Codex 6…");
  });
});
