# source ~/zenix/system/lib/env.nu

const ZENIX_ROOT_DIR = (path self | path dirname | path dirname | path dirname)
$env.ZENIX_ROOT = $ZENIX_ROOT_DIR

# Module search path
const NU_LIB_DIRS = [
    (path self | path dirname | path dirname)  # system/
    ($ZENIX_ROOT_DIR | path join "plugin")
]

# Auto-discover and load skill env vars from env.yaml
for env_yaml in (glob $"($env.ZENIX_ROOT)/*/*/env.yaml") {
    let config = (open $env_yaml)
    if ($config | get -o env | is-not-empty) {
        $config.env | load-env
    }
}

use plugin
use agent
use watcher
use work

# Interactive command aliases
alias ws = work status -i
alias as = agent sessions -i
alias al = agent launch -i
