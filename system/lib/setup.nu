# Zenix Nushell Initializer
# Handles Nushell-internal configuration and plugin discovery.
# This is called by setup after system dependencies are met.

use ~/zenix_lib/vcs.nu

const ZENIX_ROOT = (path self | path dirname | path dirname | path dirname)

def main [] {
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

    # 2. Bootstrapping Core Plugins
    # We ensure essential plugins are installed and tracked.
    print "Bootstrapping core plugins..."
    let core_plugins = ["work", "agent", "watcher"]
    let gh_org = "zenixos"

    for p in $core_plugins {
        let target = ($ZENIX_ROOT | path join "system" $p)
        let url = $"https://github.com/($gh_org)/($p).git"
        
        if not ($target | path exists) {
            try {
                let tag = (vcs latest-tag $url)
                if ($tag | is-not-empty) {
                    print $"Bootstrapping ($p) at latest tag: ($tag)"
                    vcs clone --branch $tag $url $target
                } else {
                    print $"Warning: No tags found for ($p), falling back to main."
                    vcs clone $url $target
                }
                
                vcs ignore-path $ZENIX_ROOT $target
                
                # Run plugin-specific initialization if it exists
                let init_file = ($target | path join "init.nu")
                if ($init_file | path exists) {
                    print $"Initializing ($p)..."
                    nu $init_file
                }
            } catch { |err|
                print $"Warning: Failed to bootstrap ($p): ($err.msg)"
            }
        }

        # Register plugin in load.nu if not already present
        let use_stmt = $"use ($p)"
        let load_content = (open $load_file | into string)
        if not ($load_content | str contains $use_stmt) {
            $"\n($use_stmt)\n" | save --append $load_file
            print $"Registered ($p) in ($load_file)"
        }
    }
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
    let core_plugins = ["work", "agent", "watcher"]
    let gh_org = "zenixos"

    for p in $core_plugins {
        let target = ($ZENIX_ROOT | path join "system" $p)
        let url = $"https://github.com/($gh_org)/($p).git"

        
        if not ($target | path exists) {
            try {
                let tag = (vcs latest-tag $url)
                if ($tag | is-not-empty) {
                    print $"Bootstrapping ($p) at latest tag: ($tag)"
                    vcs clone --branch $tag $url $target
                } else {
                    print $"Warning: No tags found for ($p), falling back to main."
                    vcs clone $url $target
                }
                
                vcs ignore-path $ZENIX_ROOT $target
                
                # Run plugin-specific initialization if it exists
                let init_file = ($target | path join "init.nu")
                if ($init_file | path exists) {
                    print $"Initializing ($p)..."
                    nu $init_file
                }
            } catch { |err|
                print $"Warning: Failed to bootstrap ($p): ($err.msg)"
            }
        }
    }
}
