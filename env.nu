# source ~/Codes/zenix/env.nu

$env.ZENIX_ROOT = $env.FILE_PWD
$env.PATH = ($env.PATH | prepend ($env.ZENIX_ROOT | path join "bin"))

# Module search paths (must be const for parse-time use resolution)
const ZENIX_SKILLS = (path self | path dirname | path join "skills")
$env.NU_LIB_DIRS = [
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
