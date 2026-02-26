# Run a closure with a timeout using nushell's job mailbox IPC
#
# Returns: { ok: bool, value: any, timed_out: bool }
# On success: { ok: true, value: <closure result>, timed_out: false }
# On timeout: { ok: false, value: null, timed_out: true }
# On error:   { ok: false, value: <error msg>, timed_out: false }

export def main [timeout: duration, closure: closure] {
    let caller = (job id)
    let jid = (job spawn {
        let result = try {
            { ok: true, value: (do $closure), timed_out: false }
        } catch {|e|
            { ok: false, value: ($e.msg | default ""), timed_out: false }
        }
        $result | job send $caller
    })

    let result = try { job recv --timeout $timeout } catch { null }

    match $result {
        null => {
            job kill $jid
            { ok: false, value: null, timed_out: true }
        }
        _ => $result
    }
}
