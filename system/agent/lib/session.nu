# Session index (TSV-backed)

const AGENT_DIR = (path self | path dirname | path join "..")
const INDEX_FILE = ($AGENT_DIR | path join "data/sessions.tsv")
const CONFIG_FILE = ($AGENT_DIR | path join "config/provider.yaml")

def ensure-index [] {
    mkdir ($INDEX_FILE | path dirname)
    if not ($INDEX_FILE | path exists) {
        "display_id\tsession_id\tframework\tproject\n" | save $INDEX_FILE
    }
}

export def add [display_id: string, session_id: string, framework: string, project: string] {
    ensure-index
    ([$display_id $session_id $framework $project] | str join "\t")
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

# Scan framework session dirs, rebuild index (dedup by display_id, keep last)
export def sync [] {
    ensure-index
    let config = (open $CONFIG_FILE)
    let existing = (open $INDEX_FILE)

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
            | each {|jsonl|
                let session_id = ($jsonl | path basename | str replace ".jsonl" "")
                let display_id = $"($prefix)-($session_id | str substring 0..8)"
                let ws_dir = ($env.HOME | path join $".workspace/($display_id)")
                let project = if ($ws_dir | path join ".repo_root" | path exists) {
                    open ($ws_dir | path join ".repo_root") | str trim
                } else { "" }
                { display_id: $display_id, session_id: $session_id, framework: $fw_name, project: $project }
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
