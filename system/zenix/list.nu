#!/usr/bin/env nu
# description: List available skills

use ./lib/skill-discover.nu

# List available skills
export def main [] {
    skill-discover list | select name category description
}
