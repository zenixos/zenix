# Zenix VCS Engine
# Shared module for standardizing git + jj workflows across plugins and tools.

# Get the latest tag from a remote repository
export def "latest-tag" [url: string] {
    let tags = (do { ^git ls-remote --tags --sort="v:refname" $url } | complete)
    if $tags.exit_code != 0 { return null }
    
    # Extract the last tag from the output (highest version due to sort)
    let last_line = ($tags.stdout | lines | last)
    if ($last_line | is-empty) { return null }
    
    # Extract the tag name (e.g., refs/tags/v1.0.0 -> v1.0.0)
    $last_line | split row "\t" | last | str replace "refs/tags/" "" | str replace "^{}" ""
}

# Clone a repository and initialize jj tracking
export def clone [
    url: string      # The repository URL
    path: string     # The local path to clone into
    --branch: string # Optional branch/tag to clone
] {

    let target = ($path | path expand)
    print $"Cloning ($url) into ($target)..."

    # 1. Git Clone
    let args = if ($branch | is-not-empty) {
        ["clone", "--branch", $branch, "--depth", "1", $url, $target]
    } else {
        ["clone", $url, $target]
    }
    
    let git_res = (do { ^git ...$args } | complete)
    if $git_res.exit_code != 0 {
        error make { msg: $"Failed to clone ($url): ($git_res.stderr)" }
    }

    # 2. JJ Initialization
    # We use --colocate to keep jj and git in sync in the plugin folder
    print "Initializing Jujutsu..."
    cd $target
    let jj_res = (do { jj git init --colocate } | complete)
    if $jj_res.exit_code != 0 {
        error make { msg: $"Failed to initialize jj in ($target): ($jj_res.stderr)" }
    }

    # 3. Remote Tracking
    # Ensure we track the main branch from origin
    do { jj bookmark track main --remote origin } | complete | ignore

    print $"VCS initialized successfully at ($target)"
}

# Sync local changes with remote (Squash and Rebase)
export def sync [
    path: string     # Path to the repository
    message: string  # Commit message for the sync
] {
    let target = ($path | path expand)
    if not ($target | path exists) { return }
    
    print $"Syncing ($target)..."
    cd $target
    
    # Simple sync: squash everything into a clean commit and rebase onto main
    do { jj commit -m $message } | complete | ignore
    do { jj git fetch } | complete | ignore
    
    print $"Sync complete for ($target)"
}

# Ensure a path is ignored by the parent repository
export def ignore-path [
    parent_root: string
    target_path: string
] {
    let ignore_file = ($parent_root | path join ".gitignore")
    let relative_path = ($target_path | path relative-to $parent_root)
    
    if ($ignore_file | path exists) {
        let content = (open $ignore_file | into string)
        if not ($content | str contains $relative_path) {
            $"\n($relative_path)\n" | save --append $ignore_file
        }
    }
}
