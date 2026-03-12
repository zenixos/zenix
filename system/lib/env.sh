# Zenix Bash Shim
# Source this file to enable the 'n' command for Nushell interop

n() {
    # -l: login mode (loads env)
    # -c: executes the command string
    nu -l -c "source /Users/zhengyishen/.workspace/oc-8094a63d/system/lib/env.nu; $*"
}

# Export for use in subshells (suppressing verbose output in some shells)
export -f n > /dev/null 2>&1


# Optional: Add common jj aliases if needed
alias j="jj"
alias jst="jj st"
