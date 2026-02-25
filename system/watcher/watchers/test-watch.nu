#!/usr/bin/env nu
# cron: */5 * * * *

export def poll [] {
    date now | format date "%Y-%m-%d %H:%M"
}

export def main [data: string] {
    print $"time changed: ($data)"
}
