#!/usr/bin/env bash

# Herdr's default pane shell (config.toml terminal.default_shell). Panes in a
# workspace labelled "kim" open a plain SSH shell on Kim, so Herdr stays the
# only multiplexer; every other pane, and every pane on Kim, starts Fish.
# No errexit: a failed workspace lookup must fall through to Fish.
if [ -n "${HERDR_WORKSPACE_ID:-}" ] && [ "$(hostname -s)" != "kim" ]; then
  workspace_label=$(
    herdr workspace get "$HERDR_WORKSPACE_ID" 2>/dev/null |
      jq -r '.result.workspace.label // empty' 2>/dev/null
  )

  if [ "$workspace_label" = "kim" ]; then
    exec fleet shell kim
  fi
fi

exec fish "$@"
