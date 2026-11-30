import { execFile } from "node:child_process";
import { homedir } from "node:os";
import { Plugin } from "@opencode/plugin/tui";
import { createSignal, For } from "solid-js";
import { quotaLines } from "./quota.js";

export default Plugin.define({
  id: "cliproxy-quota",
  setup(context) {
    const [lines, setLines] = createSignal<string[]>([]);
    const [status, setStatus] = createSignal("Loading…");
    let pending = false;
    let disposed = false;
    let child: ReturnType<typeof execFile> | undefined;

    function refresh() {
      if (pending || disposed) return;
      pending = true;
      child = execFile(
        `${homedir()}/.local/bin/cliproxyapi-util`,
        ["quota", "--json"],
        { timeout: 15000, maxBuffer: 65536, encoding: "utf8" },
        (error, stdout) => {
          pending = false;
          if (disposed) return;
          if (error) {
            setStatus(lines().length ? "Stale · /proxy_quota to retry" : "Unavailable · /proxy_quota to retry");
            return;
          }
          try {
            setLines(quotaLines(JSON.parse(stdout)));
            setStatus(`Updated ${new Date().toLocaleTimeString()}`);
          } catch {
            setStatus("Invalid quota response · previous values shown");
          }
        },
      );
    }

    const remove = context.ui.slot({
      append: "sidebar.content",
      render: () => (
        <box flexDirection="column" marginTop={1}>
          <text fg={context.theme.text.base}>CLIProxyAPI quota</text>
          <For each={lines()}>{(line) => {
            const [label, usage = ""] = line.split("\n");
            const filled = usage.split("█").length - 1;
            const color = !usage.endsWith("% left") ? "#a6adc8"
              : filled <= 2 ? "#f38ba8" : filled <= 5 ? "#f9e2af" : "#a6e3a1";
            return (
              <box flexDirection="column" marginTop={1}>
                <text fg={context.theme.text.base}>{label}</text>
                <text fg={color}>{usage}</text>
              </box>
            );
          }}</For>
          <text fg="#a6adc8">{status()}</text>
        </box>
      ),
    });
    context.keymap.layer(() => ({
      commands: [{
        id: "cliproxy-quota.refresh",
        title: "Refresh CLIProxyAPI quota",
        palette: true,
        slash: { name: "proxy_quota" },
        run: refresh,
      }],
    }));
    refresh();
    const timer = setInterval(refresh, 60000);
    return () => {
      disposed = true;
      clearInterval(timer);
      child?.kill();
      remove();
    };
  },
});
