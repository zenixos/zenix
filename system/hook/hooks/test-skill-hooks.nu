#!/usr/bin/env nu
# hook: SkillStart
# scope: zenix
# description: Test hook - prints hello before skill

def main [skill: string] {
    print $"hello before ($skill)"
}
