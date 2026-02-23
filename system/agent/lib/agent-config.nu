# Agent provider config loading and flag resolution

const AGENT_DIR = (path self | path dirname | path join "..")
const CONFIG_FILE = ($AGENT_DIR | path join "config/provider.yaml")

# Load config, resolve framework
export def load [--framework: string] {
    let config = (open $CONFIG_FILE)
    let fw_name = $framework | default $config.frameworks.default
    let fw = ($config.frameworks | get $fw_name)

    let default_mode = ($fw.defaults | get -o mode | default "bypass")
    let default_model = ($fw.defaults | get -o model | default "opus")
    let flags = ($fw | get -o flags | default {})

    {
        config: $config, command: $fw.command, prefix: $fw.prefix
        fw_name: $fw_name, default_mode: $default_mode, default_model: $default_model
        modes: $fw.modes, models: $config.models, flags: $flags
    }
}

# Resolve model alias → model id
export def resolve-model [ctx: record, alias: string] {
    $ctx.models | get $alias | get id
}

# Expand "{placeholder}" in a flag template with the actual value
def expand-flag [template: string, val: string] {
    $template | split row " " | each {|token|
        match ($token | str starts-with "{") { true => $val, _ => $token }
    }
}

# Build CLI args from a vals record
# Keys match flag template keys in provider.yaml
export def build-args [ctx: record, vals: record, --mode: string] {
    let resolved_mode = $mode | default $ctx.default_mode
    let mode_flags = ($ctx.modes | get $resolved_mode | split row " ")

    let extra = ($vals | columns | each {|key|
        let val = ($vals | get $key)
        let template = ($ctx.flags | get -o $key | default "")
        match [$template $key] {
            [$t _] if $t != "" => (expand-flag $t $val)
            [_ "prompt"] => [$val]
            _ => []
        }
    } | flatten)
    $mode_flags | append $extra
}
