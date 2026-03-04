use agent-config.nu

export def load [--framework: string] {
    let config = (open $agent_config.PROVIDER_FILE)
    let fw_name = $framework | default $config.framework
    { config: $config, fw: ($config.frameworks | get $fw_name), fw_name: $fw_name }
}

# Build CLI args from a vals record
export def build-args [ctx: record, vals: record, --mode: string, --model: string] {
    let vals = if $model != null {
        let m = $ctx.config.models | get $model
        let model_id = $m | get -o $ctx.fw_name | default $m.id
        $vals | insert model $model_id
    } else { $vals }

    let mode_str = $ctx.fw.modes | get ($mode | default $ctx.fw.defaults.mode)
    let mode_flags = if ($mode_str | is-empty) { [] } else { $mode_str | split row " " }
    
    let extra = $vals | items {|k, v|
        match [($ctx.fw.flags | get -o $k), $k] {
            [null, "prompt"] => [$v]
            [null, _] => []
            [$flag, _] => [$flag, $v]
        }
    } | flatten

    $mode_flags | append $extra
}
