# Remote skill execution via mesh daemon
# Returns result or null if unavailable

const MESH_URL = "http://localhost:5001"

# Invoke skill on mesh network, returns output string or null
export def main [skill: string, cmd: string, args: list] {
    let alive = try { http get $"($MESH_URL)/health" } catch { null }
    if $alive == null { return null }

    try {
        let result = http post --content-type application/json $"($MESH_URL)/execute" {
            skill: $skill, command: $cmd, args: $args
        }
        match [($result.stdout? | default null) ($result.stderr? | default null)] {
            [$out _] if $out != null => $out
            [_ $err] if $err != null => { print -e $err; null }
            _ => null
        }
    } catch {
        null
    }
}
