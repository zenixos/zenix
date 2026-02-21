# Agent provider config loading and flag resolution

const AGENT_DIR = (path self | path dirname | path join "..")
const CONFIG_FILE = ($AGENT_DIR | path join "config/provider.yaml")

# Load config, resolve framework
export def load [--framework: string] {
    let config = (open $CONFIG_FILE)
    let fw_name = if $framework != null { $framework } else { $config.frameworks.default }
    let fw = ($config.frameworks | get $fw_name)

    {
        config: $config
        command: $fw.command
        prefix: $fw.prefix
        fw_name: $fw_name
        default_mode: ($fw.defaults | get -o mode | default "bypass")
        default_model: ($fw.defaults | get -o model | default "opus")
        modes: $fw.modes
        models: $config.models
        flags: ($fw | get -o flags | default {})
    }
}

# Resolve model alias → model id
export def resolve-model [ctx: record, alias: string] {
    $ctx.models | get $alias | get id
}

# Expand "{placeholder}" in a flag template with the actual value
def expand-flag [template: string, val: string] {
    let tokens = ($template | split row " ")
    mut result = []
    for token in $tokens {
        if ($token | str starts-with "{") {
            $result = ($result | append $val)
        } else {
            $result = ($result | append $token)
        }
    }
    $result
}

# Build CLI args from a vals record
# Keys match flag template keys in provider.yaml
export def build-args [ctx: record, vals: record, --mode: string] {
    let resolved_mode = if $mode != null { $mode } else { $ctx.default_mode }
    let mode_flags = ($ctx.modes | get $resolved_mode | split row " ")

    $vals | columns
    | reduce -f $mode_flags {|key, acc|
        let val = ($vals | get $key)
        let template = ($ctx.flags | get -o $key | default "")
        if $template != "" {
            $acc | append (expand-flag $template $val)
        } else if $key == "prompt" {
            $acc | append [$val]
        } else {
            $acc
        }
    }
}
