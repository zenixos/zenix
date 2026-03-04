# Call Anthropic Messages API
# Reads endpoint + auth from provider.yaml, model from config defaults

use ./agent-provider.nu

export def main [--model: string]: list -> string {
    let messages = $in
    let ctx = (agent-provider load)
    let default_model = $ctx.fw.defaults.model
    let model_id = $model | default ($ctx.config.models | get $default_model | get id)
    let provider_name = ($ctx.config.models | get $default_model | get provider)
    let provider = ($ctx.config.providers | get $provider_name)
    let url = $provider.endpoint

    # Try oauth first, fall back to api key
    let oauth = ($env | get -o $provider.oauth_key_env | default "")
    let api_key = ($env | get -o $provider.api_key_env | default "")

    let base_headers = {
        "anthropic-version": "2023-06-01"
        "content-type": "application/json"
    }

    let auth_headers = match [$oauth $api_key] {
        [$o _] if $o != "" => { "Authorization": $"Bearer ($o)", "anthropic-beta": "oauth-2025-04-20" }
        [_ $k] if $k != "" => { "x-api-key": $k }
        _ => (error make { msg: $"No API token. Set ($provider.oauth_key_env) or ($provider.api_key_env)" })
    }

    let headers = ($base_headers | merge $auth_headers)

    let body = {
        model: $model_id
        max_tokens: 4096
        messages: $messages
    }

    let header_list = ($headers | transpose key value | reduce -f [] {|r, acc| $acc | append $r.key | append $r.value })
    let resp = (http post --headers $header_list --content-type "application/json" $url $body)

    $resp.content
    | where type == "text"
    | each { $in.text }
    | str join "\n"
}
