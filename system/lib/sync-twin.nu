# Zenix/Xenix Twin Synchronization Tool
# This utility allows for logical diffing and synchronization between the stable and experimental repositories.

const ZENIX_ROOT = "~/zenix"
const XENIX_ROOT = "~/Codes/xenix"

# Normalized tokens for logical comparison
const TOKENS = [
    { zenix: "zenix", xenix: "xenix", norm: "[[PROJ_NAME]]" },
    { zenix: "ZENIX", xenix: "XENIX", norm: "[[PROJ_CAPS]]" },
    { zenix: "Zenix", xenix: "Xenix", norm: "[[PROJ_PASCAL]]" },
    { zenix: "~/zenix_lib", xenix: "~/xenix_lib", norm: "[[LIB_PATH]]" },
    { zenix: "n()", xenix: "x()", norm: "[[SHIM_FUNC]]" }
]

# Get the absolute path for a project file
def "get-path" [root: string, rel_path: string] {
    $root | path expand | path join $rel_path
}

# Normalize content for comparison
def normalize [content: string, type: string] {
    let mut result = $content
    for t in $TOKENS {
        let pattern = (if $type == "zenix" { $t.zenix } else { $t.xenix })
        $result = ($result | str replace --all $pattern $t.norm)
    }
    $result
}

# Transform content from one project to another
def transform [content: string, from: string, to: string] {
    let mut result = $content
    for t in $TOKENS {
        let find = (if $from == "zenix" { $t.zenix } else { $t.xenix })
        let replace = (if $to == "zenix" { $t.zenix } else { $t.xenix })
        $result = ($result | str replace --all $find $replace)
    }
    $result
}

# Compare logic between Zenix and Xenix
export def diff [
    path: string # Relative path to the file (e.g. system/lib/setup.nu)
] {
    let z_path = (get-path $ZENIX_ROOT $path)
    let x_path = (get-path $XENIX_ROOT $path)

    if not ($z_path | path exists) { print $"Error: Zenix file missing: ($z_path)"; return }
    if not ($x_path | path exists) { print $"Error: Xenix file missing: ($x_path)"; return }

    let z_norm = (normalize (open $z_path | into string) "zenix")
    let x_norm = (normalize (open $x_path | into string) "xenix")

    if $z_norm == $x_norm {
        print "No logical differences found."
    } else {
        # Use external diff for a clean colored output
        let tmp_z = (mktemp)
        let tmp_x = (mktemp)
        $z_norm | save $tmp_z
        $x_norm | save $tmp_x
        ^diff -u $tmp_z $tmp_x | complete | get stdout
    }
}

# Synchronize logic between Zenix and Xenix
export def sync [
    path: string, # Relative path to the file
    --to: string  # Target project: 'zenix' or 'xenix'
] {
    if $to not-in ["zenix", "xenix"] {
        print "Error: --to must be 'zenix' or 'xenix'"; return
    }

    let from = (if $to == "zenix" { "xenix" } else { "zenix" })
    let src_root = (if $from == "zenix" { $ZENIX_ROOT } else { $XENIX_ROOT })
    let dst_root = (if $to == "zenix" { $ZENIX_ROOT } else { $XENIX_ROOT })

    let src_path = (get-path $src_root $path)
    let dst_path = (get-path $dst_root $path)

    if not ($src_path | path exists) { print $"Error: Source missing: ($src_path)"; return }

    print $"Syncing logic: ($from) -> ($to) for ($path)"
    let content = (open $src_path | into string)
    let transformed = (transform $content $from $to)
    
    $transformed | save --force $dst_path
    print "Sync complete."
}
