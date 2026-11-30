import { expect, test } from "bun:test";
import { quotaLines } from "./quota.js";

test("shows remaining quota and pool readiness, preserving unknown usage", () => {
  expect(quotaLines({ version: 1, families: [
    { family: "codex", status: "available", usedPercent: 0, readyAccounts: 1, totalAccounts: 2 },
    { family: "claude", status: "available", readyAccounts: 2, totalAccounts: 2 },
  ] })).toEqual(["Codex · 1/2 ready\n██████████ 100% left", "Claude · 2/2 ready\n?????????? usage unknown"]);
});

test("bars distinguish partial and exhausted quota", () => {
  expect(quotaLines({ version: 1, families: [
    { family: "grok", status: "available", usedPercent: 70, readyAccounts: 1, totalAccounts: 1 },
    { family: "codex", status: "available", usedPercent: 100, readyAccounts: 0, totalAccounts: 2 },
  ] })).toEqual(["Grok · 1/1 ready\n███░░░░░░░ 30% left", "Codex · 0/2 ready\n░░░░░░░░░░ 0% left"]);
});

test("rejects incompatible responses and invalid percentages", () => {
  expect(() => quotaLines({ version: 2, families: [] })).toThrow();
  expect(() => quotaLines({ version: 1, families: [
    { family: "grok", status: "available", usedPercent: 101, readyAccounts: 1, totalAccounts: 1 },
  ] })).toThrow();
});
