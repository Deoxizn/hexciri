import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    ('bin/hexciri-menu-keybindings',
     r'''keybindings_cache_key() {
  local lang hash _
  lang=$(hexciri-language 2>/dev/null) || lang=""

  read -r hash _ < <(
    {
      printf 'v22\n'
      leading_keyboard
      printf '%s\n' "$lang"
      [[ -n $lang ]] && cat "$HEXCIRI_PATH/default/i18n/$lang/keybindings.json" 2>/dev/null
      hyprctl devices 2>/dev/null | grep -F 'active keymap:'
      cat "$key_names_file" 2>/dev/null
      hyprctl binds 2>/dev/null
    } | sha256sum
  )
  printf '%s\n' "$hash"
}

refresh_keybindings_cache() {
''',
     r'''keybindings_cache_key() {
  local lang hash _ batch f
  lang=$(hexciri-language 2>/dev/null) || lang=""

  # Fetch all Hyprland state in one batched IPC call (falls back to separate
  # calls for older Hyprland or test stubs that don't handle --batch).
  batch=$(hyprctl --batch "j/getoption input:kb_layout ; j/getoption input:kb_variant ; devices ; binds" 2>/dev/null || true)

  read -r hash _ < <(
    {
      printf 'v23\n'
      printf '%s\n' "$lang"
      [[ -n $lang ]] && cat "$HEXCIRI_PATH/default/i18n/$lang/keybindings.json" 2>/dev/null
      cat "$key_names_file" 2>/dev/null
      # Hyprland reports Lua binds only by an opaque dispatcher/number, so
      # editing a Lua bind's command leaves `hyprctl binds` unchanged. Hash the
      # Lua config files (including nested regional bindings) scanned by
      # build_lua_bind_cache() too.
      shopt -s nullglob globstar
      for f in "$HOME/.config/hypr"/**/*.lua "$HEXCIRI_PATH/default/hypr/bindings.lua" "$HEXCIRI_PATH/default/hypr/bindings"/**/*.lua; do
        [[ -f $f && -r $f ]] || continue
        printf 'lua:%s\n' "$f"
        cat "$f"
      done
      if [[ -n $batch ]]; then
        printf '%s\n' "$batch"
      else
        leading_keyboard
        hyprctl devices 2>/dev/null | grep -F 'active keymap:'
        hyprctl binds 2>/dev/null
      fi
    } | sha256sum
  )
  printf '%s\n' "$hash"
}

refresh_keybindings_cache() {
''',
     'keybindings_cache_key: v23 + Lua hash + batched hyprctl IPC with fallback'),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("33 patch: %d file edits applied" % len(changed))
