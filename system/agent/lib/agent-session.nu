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
    let matches = match ($INDEX_FILE | path exists) {
        true => (open $INDEX_FILE | where display_id == $display_id)
        _ => []
    }
    if ($matches | is-empty) {
        error make { msg: $"Session not found: ($display_id)" }
    }
    $matches | last
}

# Resolve meta from cache or jsonl
def resolve-meta [existing_map: record, session_id: string, jsonl_path: string, file_mtime: string] {
    let prev = ($existing_map | get -o $session_id)
    match ($prev != null and ($prev | get -o updated | default "") == $file_mtime) {
        true => { title: ($prev | get -o title | default ""), project: ($prev | get -o project | default "") }
        _ => (claude-jsonl get-meta $jsonl_path)
    }
}

# Scan a single framework's session dir
def scan-framework [fw_name: string, fw: record, existing_map: record] {
    let prefix = $fw.prefix
    let session_dir = ($fw.session_dir | path expand)
    if not ($session_dir | path exists) { return [] }

    glob $"($session_dir)/*/*.jsonl"
    | each {|jsonl_path|
        let session_id = ($jsonl_path | path basename | str replace ".jsonl" "")
        let display_id = $"($prefix)-($session_id | str substring 0..7)"
        let file_mtime = (ls $jsonl_path | first | get modified | format date "%Y-%m-%d %H:%M")
        let meta = (resolve-meta $existing_map $session_id $jsonl_path $file_mtime)
        { display_id: $display_id, session_id: $session_id, framework: $fw_name, project: $meta.project, title: $meta.title, updated: $file_mtime }
    }
}

# Scan framework session dirs, rebuild index with titles
export def sync [] {
    ensure-index
    let config = (open $CONFIG_FILE)
    let existing = match ($INDEX_FILE | path exists) {
        true => (try { open $INDEX_FILE } catch { [] })
        _ => []
    }
    let existing_map = match ($existing | is-not-empty) {
        true => ($existing | reduce -f {} {|r, acc| $acc | insert $r.session_id $r })
        _ => ({})
    }

    let scanned = ($config.frameworks
        | reject default
        | transpose name fw
        | where {|r| $r.fw | get -o session_dir | is-not-empty }
        | each {|r| scan-framework $r.name $r.fw $existing_map }
        | flatten)

    let merged = ($existing | append $scanned
        | reverse | uniq-by display_id | sort-by display_id)

    $merged | to tsv | save -f $INDEX_FILE
    print $"synced ($merged | length) sessions"
}
