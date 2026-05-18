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

source ~/zenix_lib/load.nu

# Interactive command aliases — DISABLED 2026-04-19
# Both `alias ws = work status -i` AND `def ws [] { work status -i }` fail nu 0.111
# parse-time: parser attaches `-i` to `work`'s main (no flags) instead of `status`'s
# main (where -i is valid). This blocks the entire login shell from loading.
# TODO: rewrite as `def ws [] { work status --interactive }` (try long form),
# OR use a subprocess wrapper, OR move aliases into a lazy-loaded file.
# Until then, type `work status -i` / `agent sessions -i` / `agent launch -i` in full.
# alias ws = work status -i
# alias as = agent sessions -i
# alias al = agent launch -i
