# Session index (TSV-backed)

use ./claude-jsonl.nu

const AGENT_DIR = (path self | path dirname | path join "..")
const INDEX_FILE = ($AGENT_DIR | path join "data/sessions.tsv")
const CONFIG_FILE = ($AGENT_DIR | path join "config/provider.yaml")

def ensure-index [] {
    mkdir ($INDEX_FILE | path dirname)
    if not ($INDEX_FILE | path exists) {
        "display_id\tsession_id\tframework\tproject\ttitle\tupdated\n" | save $INDEX_FILE
    }
}

export def add [display_id: string, session_id: string, framework: string, project: string] {
    ensure-index
    let updated = (date now | format date "%Y-%m-%d %H:%M")
    ([$display_id $session_id $framework $project "" $updated] | str join "\t")
    + "\n" | save --append $INDEX_FILE
}

export def lookup [display_id: string] {
    let matches = if ($INDEX_FILE | path exists) {
        open $INDEX_FILE | where display_id == $display_id
    } else { [] }
    if ($matches | is-empty) {
        error make { msg: $"Session not found: ($display_id)" }
    }
    $matches | last
}

# Scan framework session dirs, rebuild index with titles
# Incremental: only re-fetches title if jsonl is newer than current updated
export def sync [] {
    ensure-index
    let config = (open $CONFIG_FILE)
    let existing = (open $INDEX_FILE)
    let existing_map = if ($existing | is-not-empty) {
        $existing | reduce -f {} {|r, acc| $acc | insert $r.session_id $r }
    } else { {} }

    let scanned = ($config.frameworks
        | reject default
        | transpose name fw
        | where {|r| $r.fw | get -o session_dir | is-not-empty }
        | each {|r|
            let fw_name = $r.name
            let prefix = $r.fw.prefix
            let session_dir = ($r.fw.session_dir | path expand)
            if not ($session_dir | path exists) { return [] }

            glob $"($session_dir)/*/*.jsonl"
            | each {|jsonl_path|
                let session_id = ($jsonl_path | path basename | str replace ".jsonl" "")
                let display_id = $"($prefix)-($session_id | str substring 0..7)"
                let file_mtime = (ls $jsonl_path | first | get modified | format date "%Y-%m-%d %H:%M")

                # Reuse existing meta if jsonl hasn't changed
                let prev = ($existing_map | get -o $session_id)
                let meta = if $prev != null and ($prev | get -o updated | default "") == $file_mtime {
                    { title: ($prev | get -o title | default ""), project: ($prev | get -o project | default "") }
                } else {
                    claude-jsonl get-meta $jsonl_path
                }

                { display_id: $display_id, session_id: $session_id, framework: $fw_name, project: $meta.project, title: $meta.title, updated: $file_mtime }
            }
        }
        | flatten
    )

    let merged = ($existing | append $scanned
        | reverse | uniq-by display_id | sort-by display_id
    )

    $merged | to tsv | save -f $INDEX_FILE
    print $"synced ($merged | length) sessions"
}
