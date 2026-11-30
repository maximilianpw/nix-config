// The CLI owns authentication and pool aggregation; never infer missing usage as zero.
export function quotaLines(value) {
  if (value?.version !== 1 || !Array.isArray(value.families)) {
    throw new Error("Unsupported quota response");
  }
  return value.families.map((row) => {
    if (!row || !["codex", "claude", "grok"].includes(row.family)
      || typeof row.status !== "string"
      || !Number.isInteger(row.readyAccounts) || row.readyAccounts < 0
      || !Number.isInteger(row.totalAccounts) || row.totalAccounts < row.readyAccounts
      || (row.usedPercent != null && (!Number.isFinite(row.usedPercent)
        || row.usedPercent < 0 || row.usedPercent > 100))) {
      throw new Error("Invalid quota family");
    }
    const remainingPercent = row.usedPercent == null ? null : 100 - row.usedPercent;
    const filled = remainingPercent == null ? 0 : Math.round(remainingPercent / 10);
    const bar = remainingPercent == null ? "??????????" : "█".repeat(filled) + "░".repeat(10 - filled);
    const remaining = remainingPercent == null ? "usage unknown" : `${remainingPercent}% left`;
    const status = row.status === "available" ? remaining : row.status.replace(/[^a-z_-]/gi, "").slice(0, 32);
    const name = row.family === "codex" ? "Codex" : row.family === "claude" ? "Claude" : "Grok";
    return `${name} · ${row.readyAccounts}/${row.totalAccounts} ready\n${bar} ${status}`;
  });
}
