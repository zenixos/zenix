# Claude Code JSONL session parser

# Parse first user entry — returns { title, project }
export def get-meta [jsonl_path: string, --max-len: int = 60] {
    let lines = (open $jsonl_path | lines | take 20)
    let user_lines = ($lines | where {|l| $l | str contains '"type":"user"'})
    if ($user_lines | is-empty) { return { title: "", project: "" } }
    try {
        let entry = ($user_lines | first | from json)
        let title = ($entry.message.content | str substring 0..($max_len))
        let project = ($entry | get -o cwd | default "")
        { title: $title, project: $project }
    } catch { { title: "", project: "" } }
}

# Parse all messages from a jsonl file (user + assistant text only)
export def get-messages [jsonl_path: string, --last: int = 20] {
    let lines = (open $jsonl_path | lines)
    let msg_lines = ($lines | where {|l|
        ($l | str contains '"type":"user"') or ($l | str contains '"type":"assistant"')
    })

    let messages = ($msg_lines | each {|l|
        let entry = ($l | from json)
        let msg = $entry.message
        let desc = ($msg.content | describe)
        let text = if ($desc == "string") {
            $msg.content
        } else if ($desc | str starts-with "table") {
            let text_blocks = ($msg.content | where {|b| ($b | get -o type | default "") == "text" })
            if ($text_blocks | is-empty) { "" } else { $text_blocks | each {|b| $b.text } | str join "\n" }
        } else { "" }
        { role: $msg.role, content: $text }
    } | where {|m| $m.content | is-not-empty })

    $messages | last $last
}
