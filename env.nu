# source ~/Codes/zenix/env.nu

const ZENIX_ROOT_DIR = (path self | path dirname)
$env.ZENIX_ROOT = $ZENIX_ROOT_DIR
$env.PATH = ($env.PATH | prepend ($env.ZENIX_ROOT | path join "bin"))

# Auto-discover skills: set $env.<NAME>_DIR and load env.yaml
for skill_md in (glob $"($env.ZENIX_ROOT)/skills/*/*/SKILL.md") {
    let dir = ($skill_md | path dirname)
    let name = ($dir | path basename | str upcase | str replace -a "-" "_")
    load-env { $"($name)_DIR": $dir }

    let env_yaml = ($dir | path join "env.yaml")
    if ($env_yaml | path exists) {
        let config = (open $env_yaml)
        if ($config | get -o env | is-not-empty) {
            $config.env | load-env
        }
    }
}
