# Call Anthropic Messages API
# Reads endpoint + auth from provider.yaml, model from config defaults

use ./config.nu

export def main [messages: list, --model: string] {
    let ctx = (config load)
    let model_id = if $model != null { $model } else { config resolve-model $ctx $ctx.default_model }
    let provider_name = ($ctx.models | get $ctx.default_model | get provider)
    let provider = ($ctx.config.providers | get $provider_name)
    let url = $provider.endpoint

    # Try oauth first, fall back to api key
    let oauth = ($env | get -o $provider.oauth_key_env | default "")
    let api_key = ($env | get -o $provider.api_key_env | default "")

    mut headers = {
        "anthropic-version": "2023-06-01"
        "content-type": "application/json"
    }

    if $oauth != "" {
        $headers = ($headers
            | insert "Authorization" $"Bearer ($oauth)"
            | insert "anthropic-beta" "oauth-2025-04-20"
        )
    } else if $api_key != "" {
        $headers = ($headers | insert "x-api-key" $api_key)
    } else {
        error make { msg: $"No API token. Set ($provider.oauth_key_env) or ($provider.api_key_env)" }
    }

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
