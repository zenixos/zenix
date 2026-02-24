#!/usr/bin/env nu
# path: /tmp/watcher-test/

export def main [file: string] {
    print $"file changed: ($file)"
}
