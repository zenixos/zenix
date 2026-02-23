# Shared output styling for zenix

# ── Colors ──

export def colors [] {
    {
        green: (ansi green), red: (ansi red), yellow: (ansi yellow)
        blue: (ansi blue), cyan: (ansi cyan), magenta: (ansi magenta)
        dim: (ansi grey), reset: (ansi reset)
    }
}

# ── Text formatters ──

export def ok [text: string] { $"(ansi green)✓(ansi reset) ($text)" }
export def warn [text: string] { $"(ansi yellow)!(ansi reset) (ansi yellow)($text)(ansi reset)" }
export def err [text: string] { $"(ansi red)x(ansi reset) (ansi red)($text)(ansi reset)" }
export def header [text: string] { $"(ansi blue)[($text)](ansi reset)" }
export def dim [text: string] { $"(ansi grey)($text)(ansi reset)" }
export def highlight [text: string] { $"(ansi cyan)($text)(ansi reset)" }
export def label [text: string] { $"(ansi green)($text)(ansi reset)" }
export def accent [text: string] { $"(ansi magenta)($text)(ansi reset)" }

# ── Renderers ──

# Status list with ✓/!/x icons and optional children
# Input: [{ name, status: "ok"|"warn"|"error", items?: [{ name, status, msg? }] }]
export def status-list [data: list] {
    $data | each {|r|
        let icon = match $r.status { "ok" => (ok $r.name), _ => (warn $r.name) }
        print $"  ($icon)"
        if ($r | get -o items) != null {
            $r.items | each {|c|
                let msg = ($c | get -o msg | default "")
                let detail = if ($msg | is-empty) { $c.name } else { [$c.name "—" $msg] | str join " " }
                let line = match $c.status {
                    "ok" => $"    (ok $c.name)"
                    "error" => $"    (err $detail)"
                    _ => $"    (warn $detail)"
                }
                print $line
            }
        }
    }
    null
}

# Padded command + description list
# Input: [{ name, description }], prefix shown before each name
export def command-list [data: list, prefix: string, --pad: int = 14] {
    $data | each {|r|
        let padded = ($r.name | fill -w $pad -a l)
        let cmd = (highlight $"($prefix) ($padded)")
        print $"  ($cmd) ($r.description)"
    }
    null
}

# Grouped list with section headers
# Input: list of records, group_by field, render closure per item
export def grouped-list [data: list, field: string, render: closure] {
    let groups = ($data | group-by { get $field } | transpose key entries)
    $groups | each {|g|
        print $"\n(header $g.key)"
        $g.entries | each {|item| do $render $item }
    }
    null
}
