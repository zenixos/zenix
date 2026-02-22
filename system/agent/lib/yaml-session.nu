# Load messages from YAML session files

const MEMORY_DIR = ("~/.zenix/data/memory/sessions" | path expand)

def extract-text [content: any] {
    let desc = ($content | describe)
    if $desc == "string" { return $content }
    if ($desc | str starts-with "table") {
        let texts = ($content
            | where {|b| ($b | get -o type | default "") == "text" }
            | each {|b| $b.text })
        if ($texts | is-not-empty) { return ($texts | str join "\n") }
    }
    ""
}

# Load messages from a YAML session file (last 20)
export def load [session_id: string, framework: string] {
    let yaml_path = ($MEMORY_DIR | path join $framework $"($session_id).yaml")
    if not ($yaml_path | path exists) {
        error make { msg: $"YAML not found: ($yaml_path)" }
    }

    (open $yaml_path).messages
    | each {|m| { role: $m.role, content: (extract-text $m.content) } }
    | where {|m| $m.content != "" }
    | last 20
}
