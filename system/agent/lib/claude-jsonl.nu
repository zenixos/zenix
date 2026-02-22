# Claude Code JSONL session parser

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

# Parse first user entry — returns { title, project }
export def get-meta [jsonl_path: string, --max-len: int = 60] {
    let user_lines = (open $jsonl_path | lines | take 20
        | where {|l| $l | str contains '"type":"user"'})
    if ($user_lines | is-empty) { return { title: "", project: "" } }

    try {
        let entry = ($user_lines | first | from json)
        let title = ($entry.message.content | str replace -a "\n" " " | str replace -a "\t" " " | str substring 0..($max_len))
        let project = ($entry | get -o cwd | default "")
        { title: $title, project: $project }
    } catch { { title: "", project: "" } }
}

# Parse all messages from a jsonl file (user + assistant text only)
export def get-messages [jsonl_path: string, --last: int = 20] {
    open $jsonl_path | lines
    | where {|l| ($l | str contains '"type":"user"') or ($l | str contains '"type":"assistant"') }
    | each {|l|
        let msg = ($l | from json).message
        { role: $msg.role, content: (extract-text $msg.content) }
    }
    | where {|m| $m.content | is-not-empty }
    | last $last
}
