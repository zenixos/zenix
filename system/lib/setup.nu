# Zenix Initializer
# Automates symlinking and configuration for new users

def main [
    --force (-f) # Overwrite existing symlinks/configs
] {
    let root = (path self | path dirname | path dirname | path dirname)
    print $"Initializing Zenix from: ($root)"

    # 1. Symlinking
    let targets = [
        { src: ($root | path join "system" "lib"), dst: "~/zenix_lib" }
    ]


    for t in $targets {
        let dst = ($t.dst | path expand)
        if ($dst | path exists) and (not $force) {
            print $"Skipping ($t.dst) (already exists). Use --force to overwrite."
        } else {
            if ($dst | path exists) { rm $dst }
            ln -s ($t.src) ($dst)
            print $"Created symlink: ($t.dst) -> ($t.src)"
        }
    }

    # 2. Nushell Integration
    let nu_config = ($nu.env-path)
    let nu_source = "source ~/zenix_lib/env.nu"
    if ($nu_config | path exists) {
        let content = (open $nu_config | into string)
        if not ($content | str contains $nu_source) {
            $"\n# Zenix project shim\n($nu_source)\n" | save --append $nu_config
            print $"Added source to Nushell env: ($nu_config)"
        } else {
            print "Nushell configuration already contains Zenix source."
        }
    } else {
        # Fallback to creating env.nu in the config directory if it doesn't exist
        let nu_dir = ($nu.default-config-dir)
        let new_env = ($nu_dir | path join "env.nu")
        mkdir $nu_dir
        $"\n# Zenix project shim\n($nu_source)\n" | save $new_env
        print $"Created and configured Nushell env: ($new_env)"
    }



    # 3. Zsh Integration
    let zsh_local = ("~/.zshrc.local" | path expand)
    let zsh_source = "source ~/zenix_lib/env.sh"
    if ($zsh_local | path exists) {
        if not (open $zsh_local | str contains $zsh_source) {
            $"\n# Zenix project shim\n($zsh_source)\n" | save --append $zsh_local
            print $"Added source to Zsh local: ($zsh_local)"
        }
    } else {
        $"\n# Zenix project shim\n($zsh_source)\n" | save $zsh_local
        print $"Created and configured: ($zsh_local)"
    }

    # 4. Plugin Discovery & Initialization
    print "Discovering plugins..."
    for plugin_init in (glob $"($root)/plugin/*/init.nu") {
        print $"Initializing plugin: ($plugin_init | path dirname | path basename)"
        nu $plugin_init
    }

    print "\nZenix setup complete! Restart your shell or source your config to begin."
}
