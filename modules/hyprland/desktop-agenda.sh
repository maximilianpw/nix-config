#!/usr/bin/env bash
set -euo pipefail

# Dux returns events even for calendars hidden in its UI. Only expose events
# belonging to known, visible calendars; never pass descriptions or guests to QML.
{
  timeout 4 dcal ipc calendars.list
  timeout 4 dcal ipc events.list "from=$1" "to=$2"
} | jq -ecs '
  if length != 2 then error("Calendar unavailable") else . end |
  INDEX(.[0][] | select(.hidden == false); .id) as $visible |
  [.[1].events[] | select($visible[.calendarId] and .status != "cancelled") |
    {summary, uid, start, end, allDay}]
'
