# Lessons Learned

## Preserve File Permissions When Editing In-Place

**Problem:** Using `grep` with redirection loses file permissions.

```bash
# BAD: Creates new file with default permissions (644)
grep -v 'pattern' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
# Original executable bit (755) is LOST
```

**Why:** Redirection (`>`) creates a new file with default umask. The `mv` replaces the original, discarding its permissions.

**Solutions:**

```bash
# Option 1: sed -i (edits in-place, preserves permissions)
sed -i '' '/pattern/d' "$f"

# Option 2: Preserve permissions manually
mode=$(stat -f %Lp "$f")  # macOS
grep -v 'pattern' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
chmod "$mode" "$f"

# Option 3: Use sponge (from moreutils)
grep -v 'pattern' "$f" | sponge "$f"
```

**Rule:** When editing files in-place, prefer `sed -i` or explicitly preserve permissions.
