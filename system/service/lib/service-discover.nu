# Discover local skills that expose service endpoints
# Scans all tiers for skills with config/service.yaml

# Find service-enabled skills across all tiers
export def main [] {
    glob $"($env.ZENIX_ROOT)/*/*/config/service.yaml"
    | each {|f|
        let skill_dir = ($f | path dirname | path dirname)
        let skill_name = ($skill_dir | path basename)
        let tier = ($skill_dir | path dirname | path basename)
        let config = (open $f | get -o service | default {})
        let users_file = ($skill_dir | path join "config/users.yaml")
        let accounts = if ($users_file | path exists) {
            open $users_file | get -o users | default {} | columns
        } else { null }

        {
            name: $skill_name
            tier: $tier
            mode: ($config | get -o mode | default "fastest")
            timeout_ms: ($config | get -o timeout_ms | default 5000)
            commands: ($config | get -o commands | default {})
            accounts: $accounts
        }
    }
}
