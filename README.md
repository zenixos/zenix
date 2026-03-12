# Zenix

Autonomous agent for high-stake decision-makers — not just a coding agent.

Handles: research, writing, scheduling, browsing, code, and anything else.

## Quick Setup

To install Zenix automatically, run:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/zenixos/zenix/main/setup)"
```

Alternatively, for manual installation:

```bash
# Clone
git clone <repo> ~/zenix
cd ~/zenix

# Setup (handles Homebrew, Nushell, Jujutsu, and configs)
./setup
```


The script will handle system dependencies via `Brewfile`, create symlinks (`~/zenix`, `~/zenix_lib`), and update your shell configurations.


