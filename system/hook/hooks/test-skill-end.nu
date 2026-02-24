#!/usr/bin/env nu
# hook: SkillEnd
# scope: zenix
# description: Test hook - prints bye after skill

def main [skill: string] {
    print $"bye after ($skill)"
}
