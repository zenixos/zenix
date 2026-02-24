# Discover all watcher scripts across zenix

use ~/zenix/lib/frontmatter.nu

const SNAPSHOT_DIR = "~/.local/state/watchers/snapshots"

def infer-type [meta: record, raw: string] {
    let has_check = ($raw | lines | any {|l| $l | str starts-with "export def check" })
    let has_path = ($meta | get -o path | is-not-empty)
    let has_cron = ($meta | get -o cron | is-not-empty)
    if $has_path { "path" } else if $has_check { "check" } else if $has_cron { "cron" } else { null }
}

def build-config [file: string] {
    let raw = (open $file --raw)
    let meta = (frontmatter parse $file | default ({}))
    let type = (infer-type $meta $raw)
    if $type == null { return null }

    let name = ($file | path basename | str replace ".nu" "" | str replace ".sh" "")
    let skill = ($file | path dirname | path dirname | path basename)

    {
        name: $name, type: $type, script: $file, skill: $skill
        cron: ($meta | get -o cron | default "*/5 * * * *")
        path: ($meta | get -o path | default "")
        debounce: ($meta | get -o debounce | default "5" | into int)
        exclude: (frontmatter get-list $meta "exclude" | if ($in | is-empty) { [".DS_Store" ".git"] } else { $in })
    }
}

# Discover all watchers from */*/watchers/*.{nu,sh}
export def discover-all [] {
    glob $"($env.ZENIX_ROOT)/*/*/watchers/*.nu"
    | append (glob $"($env.ZENIX_ROOT)/*/*/watchers/*.sh")
    | each {|f| build-config $f }
    | where {|r| $r != null }
    | sort-by skill name
}

export def snapshot-dir [] { $SNAPSHOT_DIR | path expand }
