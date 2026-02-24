#!/usr/bin/env nu
# cron: */30 * * * *

export def main [] {
    print $"heartbeat: (date now | format date '%H:%M')"
}
