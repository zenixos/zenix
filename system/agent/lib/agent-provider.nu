use agent-config.nu

export def load [--framework: string] {
    let config = (open $agent_config.PROVIDER_FILE)
    let fw_name = $framework | default $config.framework
    { config: $config, fw: ($config.frameworks | get $fw_name), fw_name: $fw_name }
}

# Build CLI args from a vals record
export def build-args [ctx: record, vals: record, --mode: string, --model: string] {
    let vals = if $model != null {
        $vals | insert model ($ctx.config.models | get $model | get id)
    } else { $vals }

    let mode_flags = $ctx.fw.modes | get ($mode | default $ctx.fw.defaults.mode) | split row " "
    
    let extra = $vals | items {|k, v|
        match [($ctx.fw.flags | get -o $k), $k] {
            [null, "prompt"] => [$v]
            [null, _] => []
            [$flag, _] => [$flag, $v]
        }
    } | flatten

    $mode_flags | append $extra
}
