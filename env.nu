# source ~/Codes/zenix/env.nu

$env.ZENIX_ROOT = $env.FILE_PWD
$env.PATH = ($env.PATH | prepend ($env.ZENIX_ROOT | path join "bin"))

# Auto-discover and load skill env vars
for skill_env in (glob $"($env.ZENIX_ROOT)/skills/*/*/env.yaml") {
    let config = (open $skill_env)
    if ($config | get -o env | is-not-empty) {
        $config.env | load-env
    }
}
