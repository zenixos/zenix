# source ~/zenix/env.nu

const ZENIX_ROOT_DIR = (path self | path dirname)
$env.ZENIX_ROOT = $ZENIX_ROOT_DIR

# Module search path
const NU_LIB_DIRS = [
    (path self | path dirname | path join "system")
    (path self | path dirname | path join "plugin")
]

# Auto-discover and load skill env vars from env.yaml
for env_yaml in (glob $"($env.ZENIX_ROOT)/*/*/env.yaml") {
    let config = (open $env_yaml)
    if ($config | get -o env | is-not-empty) {
        $config.env | load-env
    }
}

use zenix

# Skill aliases
alias agent = zenix run agent
alias hook = zenix run hook
alias service = zenix run service
alias watcher = zenix run watcher
alias work = zenix run work
