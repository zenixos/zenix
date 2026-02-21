# source ~/Codes/zenix/env.nu

# Derive root from own location (works in both source and --env-config)
const ZENIX_ROOT_DIR = (path self | path dirname)
$env.ZENIX_ROOT = $ZENIX_ROOT_DIR
$env.PATH = ($env.PATH | prepend ($env.ZENIX_ROOT | path join "bin"))
const ZENIX_SKILLS = (path self | path dirname | path join "skills")
const NU_LIB_DIRS = [
    ($ZENIX_ROOT_DIR | path join "lib")
    ($ZENIX_SKILLS | path join "system")
    ($ZENIX_SKILLS | path join "core")
    ($ZENIX_SKILLS | path join "community")
    ($ZENIX_SKILLS | path join "local")
]

# Auto-discover and load skill env vars
for skill_env in (glob $"($env.ZENIX_ROOT)/skills/*/*/env.yaml") {
    let config = (open $skill_env)
    if ($config | get -o env | is-not-empty) {
        $config.env | load-env
    }
}
