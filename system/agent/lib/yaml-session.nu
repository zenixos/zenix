# Load messages from YAML session files

const MEMORY_DIR = ("~/.zenix/data/memory/sessions" | path expand)

# Load messages from a YAML session file (last 20)
export def load [session_id: string, framework: string] {
    let yaml_path = ($MEMORY_DIR | path join $framework $"($session_id).yaml")
    if not ($yaml_path | path exists) {
        error make { msg: $"YAML not found: ($yaml_path)" }
    }

    let session = (open $yaml_path)
    $session.messages
    | each {|m|
        let desc = ($m.content | describe)
        let text = if ($desc == "string") {
            $m.content
        } else if ($desc | str starts-with "table") {
            let text_blocks = ($m.content | where {|b| ($b | get -o type | default "") == "text" })
            if ($text_blocks | is-empty) { "" } else { $text_blocks | each {|b| $b.text } | str join "\n" }
        } else { "" }
        { role: $m.role, content: $text }
    }
    | where {|m| $m.content != "" }
    | last 20
}
