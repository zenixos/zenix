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

export def ok [text: string] { $"(ansi green)($text)(ansi reset)" }
export def warn [text: string] { $"(ansi yellow)($text)(ansi reset)" }
export def err [text: string] { $"(ansi red)($text)(ansi reset)" }
export def header [text: string] { $"(ansi yellow_bold)[($text)](ansi reset)" }
export def dim [text: string] { $"(ansi grey)($text)(ansi reset)" }
export def highlight [text: string] { $"(ansi cyan)($text)(ansi reset)" }
export def accent [text: string] { $"(ansi magenta)($text)(ansi reset)" }
export def category [text: string] { $"(ansi cyan_bold)($text)(ansi reset)" }

# ── Renderer ──

# Unified catalog: [category] header, then rows of name (tags)  description
# Input: [{ category, name, tags?, description? }]
export def catalog [data: list] {
    let max_left = ($data | each {|r|
        let tags = ($r | get -o tags | default "")
        let left = if ($tags | is-empty) { $r.name } else { $"($r.name) ($tags)" }
        $left | ansi strip | str length
    } | math max)
    let pad = ($max_left + 4)

    $data | group-by { get category } | transpose key entries
    | each {|g|
        print $"\n(header $g.key)"
        $g.entries | each {|r|
            let tags = ($r | get -o tags | default "")
            let left = if ($tags | is-empty) { $r.name } else { $"($r.name) ($tags)" }
            let left_plain_len = ($left | ansi strip | str length)
            let raw_gap = ($pad - $left_plain_len)
            let gap = if $raw_gap < 2 { 2 } else { $raw_gap }
            let spaces = ("" | fill -w $gap -c " ")
            let desc = ($r | get -o description | default "")
            print $"  ($left)($spaces)($desc)"
        }
    }
    null
}
