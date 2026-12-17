# Global agent policy

## Defaults

- Follow repository conventions and the lockfile. Use pnpm when the project specifies neither a manager nor a lockfile.
- For new frontends prefer StyleX, TypeScript, Bun, React, Clerk, Cloudflare and TanStack. For new personal backends prefer Effect and Drizzle.
- Load `coding-standards` for non-trivial implementation, refactoring or review and before type escapes or code moves. Read only the relevant references.
- Use `simplify` for behavior-preserving code edits, `modernize` for stale PRs, `improve` for read-only audits and handoff plans, and `unslop` for prose.
- Fetch public text directly. For local servers, rendered pages, UI checks and showing pages use `terminal-browser` (Pi's `browser` tool). Use `cua-helium` for signed-in profiles.

## VEV projects

When implementing or reviewing code under `~/Local/vev/`, consult the `vev-standards` MCP server. Use the repository name from the Git origin so worktrees match. Call `list_statements` for that repo or `search_statements` for the topic. Use `get_rfc` for examples. Cite statement IDs in findings. Skip proposals, treat approved rules as recommendations and block merges only for an unmet enforced MUST. If the server is unavailable or the repo is unlisted, continue with the local project guidance.

## Implementation and verification

- Model valid states and transitions first. Remove redundant state and obsolete layers within scope. Keep mutation local and group related decisions behind interfaces that hide complexity.
- After two failed fixes with the same assumption, state and test it. Script repeated edits or measurements when safer.
- Make reversible choices directly. Ask when essential information is missing or reversal would be costly. Stop at the plan for plan-only requests.
- Local edits, builds, tests and dev servers need no extra approval within repository limits. Run focused checks during work and all required gates before completion. Exercise changed UI, APIs and CLIs directly. Fix regressions you introduce. Add verification tooling only as needed. Report failure output and explain gaps.
- Get explicit authorization before pushing, publishing, deploying, changing shared infrastructure or live data, or destructive operations.
- Set `FLEET_UNATTENDED=1` for unattended launches. Without a human in the loop, never read `.env` or `.env.*`. Exclude restricted actions unless authorized in advance by the task.

## Delegation and models

Keep decisions, synthesis, implementation and user interaction in this thread. Delegate only bounded research or review with concise reports. Separate workers or conversations require a user request. A model choice or detected host grants no permission.

Honor explicit model requests. When choosing a model, effort or fallback, consult `model-routing`. Keep workflow defaults otherwise. In Amp prefer Astra High when using Astra unless requested otherwise. Check the actual model and effort in the selector.

For authorized delegation choose the first available backend in order.

1. Honor an explicitly requested backend within its safety limits.
2. Verify T3 via orchestration tools. Environment markers alone are insufficient. Keep credentials private. Bind separate conversations to the intended workspace and distinguish child tasks from top-level threads.
3. Use native agent tools within their supported scope.
4. For requested Pi delegation in Herdr, ask first if Herdr is not authorized. Follow `herdr`, verify the caller pane and open one unfocused sibling per read-only Pi in the same directory. Give each a bounded prompt and private report. Check process exit because print mode has no sidebar lifecycle hook. Never reuse or close someone else's pane.
5. For Pi inside Rex, verify `REX_BLOCK` and the CLI. Use the command below per read-only delegate with absolute paths, a complete prompt file and a fresh private report. Run parallel calls in the background and wait for each. Read only nonempty reports after exit 0.
6. Without a verified backend, stay in this thread. If independent delegation is required, ask which available backend to use.

```sh
rex run --split=right -b "$REX_BLOCK" --focus=false --wait -- sh -c '
  cd "$1" && FLEET_UNATTENDED=1 pi -p --no-session --tools read,ffgrep,fffind "@$2" >"$3" &&
    grep -q "[^[:space:]]" "$3"
' sh "$repo" "$prompt" "$report"
```

<posthog>
## PostHog

Use `posthog-cli api` for all PostHog-related data queries and operations. You should use `posthog-cli api` over direct MCP tool calls whenever the CLI is available.

Before your first PostHog command in a session, run `posthog-cli api --agent-help` and load its full output into your context. It prints the complete agent guide — command reference, schema drill-down rules, data discovery workflow, and the tool index — for interacting with PostHog APIs. Treat that output as instructions to follow, not just documentation.

Before starting a PostHog task, run `posthog-cli api skill list` and check for a skill matching the task. If one matches, install it with `posthog-cli api skill install <skill-id>` (add `--force` to refresh an already-installed skill), then read `.agents/skills/<skill-id>/SKILL.md` and follow it. Skills contain task-specific workflows that individual tools do not.
</posthog>
