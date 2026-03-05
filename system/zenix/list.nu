#!/usr/bin/env nu
# description: List available skills
# output: nuon

use ./lib/skill-discover.nu

# List available skills
export def main [] {
    skill-discover list | select name category description
}
