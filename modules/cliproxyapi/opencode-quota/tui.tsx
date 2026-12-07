// CLIProxyAPI quota in OpenCode's TUI, laid out like OpenCode Quota: a foldable
// panel in the session sidebar and, while no sidebar shows it, a status line
// under the message box. Data comes from `cliproxyapi-util quota --json`.
import { execFile } from "node:child_process";
import { homedir } from "node:os";
import { Plugin } from "@opencode/plugin/tui";
import { createMemo, createSignal, For, onCleanup, Show } from "solid-js";
import { levelOf, parseReport, sidebarLines, sidebarTitle, statusLine } from "./quota.js";

const REFRESH_MS = 60_000;
const DEFAULT_SIDEBAR_WIDTH = 36;

type Segment = { text: string; role: string; left?: number; bold?: boolean };
type Provider = ReturnType<typeof parseReport>[number];

export default Plugin.define({
  id: "cliproxy-quota",
  setup(context) {
    const [providers, setProviders] = createSignal<Provider[] | undefined>();
    const [failure, setFailure] = createSignal<string | undefined>();
    const [nowMs, setNowMs] = createSignal(Date.now());
    // How many sidebar panels are mounted; the status line hides while one is.
    const [sidebars, setSidebars] = createSignal(0);
    let pending = false;
    let disposed = false;
    let child: ReturnType<typeof execFile> | undefined;

    function refresh() {
      if (pending || disposed) return;
      pending = true;
      child = execFile(
        `${homedir()}/.local/bin/cliproxyapi-util`,
        ["quota", "--json"],
        { timeout: 15_000, maxBuffer: 65_536, encoding: "utf8" },
        (error, stdout) => {
          pending = false;
          if (disposed) return;
          setNowMs(Date.now());
          if (error) {
            setFailure("quota check failed");
            return;
          }
          try {
            setProviders(parseReport(JSON.parse(stdout)));
            setFailure(undefined);
          } catch {
            setFailure("invalid quota response");
          }
        },
      );
    }

    const theme = () => context.theme;
    function color(segment: Segment) {
      const t = theme();
      const level = (left: number) => {
        const name = levelOf(left);
        return name === "low" ? t.text.feedback.error.base
          : name === "warning" ? t.text.feedback.warning.base
          : t.text.feedback.success.base;
      };
      switch (segment.role) {
        case "bar":
        case "percent":
          return level(segment.left ?? 100);
        case "error":
          return t.text.feedback.error.base;
        case "arrows":
          return t.hue.accent[500] ?? t.text.base;
        case "provider":
        case "label":
          return t.text.base;
        default:
          return t.text.muted;
      }
    }

    function Line(props: { segments: Segment[] }) {
      return (
        <text wrapMode="none" selectable={false} flexShrink={0}>
          {props.segments.length === 0 ? " " : null}
          {props.segments.map((segment) => (
            <span style={{ fg: color(segment), bold: segment.bold === true }}>{segment.text}</span>
          ))}
        </text>
      );
    }

    // Shown after the rows when the last check failed; the rows keep the last good values.
    function FailureLine() {
      return (
        <Show when={failure()}>
          {(words) => <text fg={theme().text.feedback.error.base}>{`⚠ ${words()} · /proxy_quota`}</text>}
        </Show>
      );
    }

    // Plugin storage remembers whether the panel is folded; it is first read when the panel draws.
    const openSidebarStore = () => context.storage.store<{ open: boolean }>("sidebar", { initial: { open: true } });
    let sidebarStore: ReturnType<typeof openSidebarStore> | undefined;
    const sidebarState = () => (sidebarStore ??= openSidebarStore());

    function SidebarPanel() {
      const [state, update] = sidebarState();
      const [width, setWidth] = createSignal(DEFAULT_SIDEBAR_WIDTH);
      setSidebars((count) => count + 1);
      onCleanup(() => setSidebars((count) => count - 1));
      const lines = createMemo(() => {
        const current = providers();
        return current ? sidebarLines(current, { nowMs: nowMs(), width: width(), open: state.open }) : [];
      });
      return (
        <box
          flexDirection="column"
          marginTop={1}
          onSizeChange={function (this: { width: number }) {
            const measured = this.width;
            if (measured > 0) queueMicrotask(() => setWidth(measured));
          }}
        >
          <text
            wrapMode="none"
            selectable={false}
            fg={theme().text.base}
            onMouseDown={() => void update((draft) => { draft.open = !draft.open; })}
          >
            <b>{sidebarTitle(providers() ?? [], state.open)}</b>
          </text>
          <Show
            when={providers()}
            fallback={<text fg={theme().text.muted}>{failure() ? "" : "Loading quota…"}</text>}
          >
            <For each={lines()}>{(segments) => <Line segments={segments} />}</For>
          </Show>
          <FailureLine />
        </box>
      );
    }

    function StatusLine() {
      const [room, setRoom] = createSignal(0);
      const line = createMemo(() => {
        const current = providers();
        return current && room() > 0 ? statusLine(current, { nowMs: nowMs(), room: room() }) : undefined;
      });
      return (
        <box
          flexDirection="row"
          justifyContent="flex-end"
          flexGrow={1000}
          flexShrink={1}
          minWidth={0}
          overflow="hidden"
          onSizeChange={function (this: { width: number }) {
            // One spare column: OpenCode's footer can draw the box a column narrower than measured.
            const width = Math.max(0, this.width - 1);
            queueMicrotask(() => setRoom(width));
          }}
        >
          <Show when={line()}>{(segments) => <Line segments={segments()} />}</Show>
          <Show when={failure()}>
            <text wrapMode="none" flexShrink={0} fg={theme().text.feedback.error.base}> ⚠</text>
          </Show>
        </box>
      );
    }

    const removeSidebar = context.ui.slot({
      append: "sidebar.content",
      render: () => <SidebarPanel />,
    });
    const removeStatus = context.ui.slot({
      append: "prompt.footer",
      render: (props) => (
        <Show when={props.sessionID && sidebars() === 0}>
          <StatusLine />
        </Show>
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
    const timer = setInterval(refresh, REFRESH_MS);
    // Reset times count down between checks.
    const clock = setInterval(() => setNowMs(Date.now()), 60_000);
    return () => {
      disposed = true;
      clearInterval(timer);
      clearInterval(clock);
      child?.kill();
      removeSidebar();
      removeStatus();
    };
  },
});
