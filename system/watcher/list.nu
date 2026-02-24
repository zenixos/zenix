#!/usr/bin/env nu
# description: List discovered watchers

use ./lib/watcher-discover.nu

export def main [
    --data(-d)    # raw table for piping
] {
    let watchers = (watcher-discover discover-all)
    if ($watchers | is-empty) {
        print "No watchers found."
        return
    }

    if $data {
        $watchers | select name type skill cron path
    } else {
        use ~/zenix/lib/style.nu
        let data = ($watchers | each {|w|
            let tags = match $w.type {
                "check" => (style dim $w.cron)
                "path" => (style dim $w.path)
                "cron" => (style dim $w.cron)
                _ => ""
            }
            { category: $w.skill, name: $w.name, tags: $tags, description: $w.type }
        })
        style catalog $data
    }
}
