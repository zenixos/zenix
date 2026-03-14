# Zenix Nushell Initializer
# Handles Nushell-internal configuration and plugin discovery.
# This is called by setup after system dependencies are met.

use ~/zenix_lib/vcs.nu

const ZENIX_ROOT = (path self | path dirname | path dirname | path dirname)
const LOAD_FILE = ("~/zenix_lib/load.nu" | path expand)
const GH_ORG = "zenixos"
const CORE_PLUGINS = ["work", "agent", "watcher", "plugin"]

# Ensure nushell sources zenix env on startup
def setup-nushell-env [] {
    let nu_config = $nu.env-path
    let nu_source = "source ~/zenix_lib/env.nu"
    
    # Ensure load.nu exists so 'source' doesn't fail at parser-time
    if not ($LOAD_FILE | path exists) {
        "" | save $LOAD_FILE
        print $"Created empty loader: ($LOAD_FILE)"
    }
    
    if ($nu_config | path exists) {
        let content = (open $nu_config | into string)
        if not ($content | str contains $nu_source) {
            $"\n# Zenix project shim\n($nu_source)\n" | save --append $nu_config
            print $"Added Zenix source to ($nu_config)"
        }
    } else {
        let nu_dir = $nu.default-config-dir
        let new_env = ($nu_dir | path join "env.nu")
        mkdir $nu_dir
        $"\n# Zenix project shim\n($nu_source)\n" | save $new_env
        print $"Created and configured Zenix in ($new_env)"
    }
}

# Clone plugin from github at latest tag (or main)
def clone-plugin [name: string, target: string] {
    let url = $"https://github.com/($GH_ORG)/($name).git"
    let tag = (vcs latest-tag $url)
    
    if ($tag | is-not-empty) {
        print $"Bootstrapping ($name) at latest tag: ($tag)"
        vcs clone --branch $tag $url $target
    } else {
        print $"Warning: No tags found for ($name), falling back to main."
        vcs clone $url $target
    }
}

# Create data directory and symlink for plugin
def setup-data-link [name: string, target: string] {
    let data_dir = ($ZENIX_ROOT | path join "data" $name)
    let data_link = ($target | path join "data")
    
    if not ($data_dir | path exists) {
        mkdir $data_dir
        print $"Created data directory: ($data_dir)"
    }
    if not ($data_link | path exists) {
        ^ln -s $"../../data/($name)" $data_link
        print $"Created data symlink: ($data_link)"
    }
}

# Register plugin in load.nu
def register-plugin [name: string] {
    let use_stmt = $"use ($name)"
    let load_content = (open $LOAD_FILE | into string)
    
    if not ($load_content | str contains $use_stmt) {
        $"\n($use_stmt)\n" | save --append $LOAD_FILE
        print $"Registered ($name) in ($LOAD_FILE)"
    }
}

# Bootstrap a single plugin
def bootstrap-plugin [name: string] {
    let target = ($ZENIX_ROOT | path join "system" $name)
    
    if not ($target | path exists) {
        try {
            clone-plugin $name $target
            setup-data-link $name $target
        } catch { |err|
            print $"Warning: Failed to bootstrap ($name): ($err.msg)"
        }
    }
    
    register-plugin $name
}

def main [] {
    setup-nushell-env
    
    print "Bootstrapping core plugins..."
    $CORE_PLUGINS | par-each {|p| bootstrap-plugin $p }
    null
}
