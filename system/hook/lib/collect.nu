# Collect all hook configs from skills

# Collect all hooks from settings.yaml files
export def main [] {
    glob $"($env.ZENIX_ROOT)/*/*/hooks/settings.yaml"
    | each {|yaml_file|
        let hooks_dir = ($yaml_file | path dirname)
        let skill_dir = ($hooks_dir | path dirname)

        try { open $yaml_file } catch { [] }
        | each {|entry| $entry | insert hooks_dir $hooks_dir | insert skill_dir $skill_dir }
    }
    | flatten
}
