# Zenix Nushell Initializer
# Handles Nushell-internal configuration and plugin discovery.
# This is called by setup after system dependencies are met.

use ~/zenix_lib/vcs.nu

def main [] {
    let root = (path self | path dirname | path dirname | path dirname)
    
    # 1. Nushell Environment Integration
    # Adds Zenix to the native Nushell environment if not already present.
    let nu_config = ($nu.env-path)
    let nu_source = "source ~/zenix_lib/env.nu"
    let load_file = ("~/zenix_lib/load.nu" | path expand)
    
    # Ensure load.nu exists so 'source' doesn't fail at parser-time
    if not ($load_file | path exists) {
        "" | save $load_file
        print $"Created empty loader: ($load_file)"
    }
    
    if ($nu_config | path exists) {
        let content = (open $nu_config | into string)
        if not ($content | str contains $nu_source) {
            $"\n# Zenix project shim\n($nu_source)\n" | save --append $nu_config
            print $"Added Zenix source to ($nu_config)"
        }
    } else {
        # Fallback if env.nu doesn't exist (e.g. fresh Nushell install)
        let nu_dir = ($nu.default-config-dir)
        let new_env = ($nu_dir | path join "env.nu")
        mkdir $nu_dir
        $"\n# Zenix project shim\n($nu_source)\n" | save $new_env
        print $"Created and configured Zenix in ($new_env)"
    }

    # 2. Bootstrapping Core Plugins
    # We ensure essential plugins are installed and tracked.
    print "Bootstrapping core plugins..."
    let core_plugins = [
        { name: "work", url: "https://github.com/zenixos/plugin-work.git" }
        { name: "agent", url: "https://github.com/zenixos/plugin-agent.git" }
    ]

    for p in $core_plugins {
        let target = ($root | path join "system" "plugin" $p.name)
        if not ($target | path exists) {
            try {
                vcs clone $p.url $target
                vcs ignore-path $root $target
            } catch { |err|
                print $"Warning: Failed to bootstrap ($p.name): ($err.msg)"
            }
        }
    }

    # 3. Plugin Discovery & Initialization
    # Runs init.nu for any plugins that require custom setup.
    for plugin_init in (glob $"($root)/system/plugin/*/init.nu") {
        print $"Initializing plugin: ($plugin_init | path dirname | path basename)"
        nu $plugin_init
    }
}
