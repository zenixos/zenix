#!/usr/bin/env nu
# Shared fzf picker with zenix defaults

# Extract single-char keys from keys string for unbind
# "u/d: scroll | h: back" → ["u", "d", "h"]
def extract-keys [keys: string] {
    $keys 
    | split row "|" 
    | each { str trim | split row ":" | first | split row "/" } 
    | flatten 
    | each { str trim }
    | where { ($in | str length) == 1 }
}

# Build header line
# "l: files" → "─── j/k: ↑/↓ | l: files | q: quit ───"
def build-header [keys?: string, header?: string] {
    let key_part = if ($keys | is-empty) {
        "j/k: ↑/↓ | q: quit"
    } else {
        $"j/k: ↑/↓ | ($keys) | q: quit"
    }
    if ($header | is-empty) {
        $"─── ($key_part) ───"
    } else {
        $"($header)\n─── ($key_part) ───"
    }
}

# Build search mode toggle binds with custom unbind keys
def build-search-binds [extra_keys: list<string>] {
    let all_keys = ["j", "k"] | append $extra_keys | uniq | str join ","
    [
        $"/:enable-search+change-prompt\(/ \)+unbind\(($all_keys)\)"
        $"esc:disable-search+change-prompt\(> type / to search \)+clear-query+rebind\(($all_keys)\)"
    ]
}

# Convert bind records to fzf args
# [{key: "l", cmd: "execute(...)"}] → ["--bind", "l:execute(...)"]
def build-bind-args [binds: list<record>] {
    $binds | each { |b| ["--bind", $"($b.key):($b.cmd)"] } | flatten
}

# ══════════════════════════════════════════════════════════════
# Main picker
# ══════════════════════════════════════════════════════════════

export def picker [
    --listen: string              # Socket path for live reload
    --header: string              # Custom header line (above keybindings)
    --keys: string                # Keybindings to show: "l: files | h: back"
    --bind: list<record>          # Binds: [{key: "l", cmd: "execute(...)"}]
    --preview: string             # Preview command
    --preview-window: string      # Preview window config (default: up:85%)
    --read0                       # Null-separated input
    --ansi                        # Enable ansi colors
    --nth: string                 # Field to match (e.g., "4.." for 4th field onwards)
] {
    # Extract custom keys for unbind
    let extra_keys = if ($keys | is-empty) { [] } else { extract-keys $keys }
    
    # Build args
    let header_line = build-header $keys $header
    let search_binds = build-search-binds $extra_keys
    let custom_binds = if ($bind | is-empty) { [] } else { build-bind-args $bind }
    
    # Base fzf args
    mut args = [
        --layout=reverse
        $"--header=($header_line)"
        "--prompt=> type / to search "
        --disabled
        # vim nav
        "--bind=j:down,k:up"
        "--bind=q:abort"
        # preview scroll
        "--bind=ctrl-u:preview-half-page-up,ctrl-d:preview-half-page-down"
    ]
    
    # Search mode toggles
    $args = $args | append ($search_binds | each { $"--bind=($in)" })
    
    # Optional args
    if $listen != null { $args = $args | append $"--listen=($listen)" }
    if $preview != null { $args = $args | append $"--preview=($preview)" }
    let pw = if ($preview_window | is-empty) { "up:85%" } else { $preview_window }
    $args = $args | append $"--preview-window=($pw)"
    if $read0 { $args = $args | append "--read0" }
    if $ansi { $args = $args | append "--ansi" }
    if $nth != null { $args = $args | append $"--nth=($nth)" }
    
    # Custom binds
    $args = $args | append $custom_binds
    
    $in | fzf ...$args
}

# ══════════════════════════════════════════════════════════════
# Predefined styles / presets
# ══════════════════════════════════════════════════════════════

# Drill-down style: l/enter to go deeper, h to go back
export def nav-bind [cmd: string] {
    [
        { key: "l", cmd: $"execute\(($cmd)\)" }
        { key: "enter", cmd: $"execute\(($cmd)\)" }
        { key: "h", cmd: "ignore" }
    ]
}

# Preview scroll style: u/d for preview, h to go back
export def preview-bind [] {
    [
        { key: "u", cmd: "preview-half-page-up" }
        { key: "d", cmd: "preview-half-page-down" }
        { key: "h", cmd: "abort" }
        { key: "l", cmd: "ignore" }
        { key: "enter", cmd: "ignore" }
    ]
}
