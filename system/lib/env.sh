# Zenix Bash Shim
# Source this file to enable the 'n' command for Nushell interop

n() {
    # Sources its own env, no login shell needed
    nu -c "source ~/zenix_lib/env.nu; $*"
}

# Export for use in subshells (suppressing verbose output in some shells)
export -f n > /dev/null 2>&1

# Optional: Add common jj aliases if needed
alias j="jj"
alias jst="jj st"
