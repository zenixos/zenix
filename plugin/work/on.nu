#!/usr/bin/env nu
# description: Start work on a task

# Start work on a task
export def main [task: string] {
    print $"TODO: work on ($task)"
}
