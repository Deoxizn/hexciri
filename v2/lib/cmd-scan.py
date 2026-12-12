#!/usr/bin/env python3
"""Precise hexciri-* command scan for the placed tree.

The old scan was `grep -oE 'hexciri-[a-z0-9-]+'` over every file, which
turned layer namespaces, notification hint keys, temp-file prefixes,
systemd unit names and comments into "missing commands". This keeps the
same roots but only extracts tokens from places where a command is
actually invoked:

  * shell command position (start of line, after ; & | ( $( ` ! if
    then do else elif while until exec env timeout return)
  * QML/JS argv arrays, first element: execArgv(["cmd", ...])
  * QML/JS process command arrays, first element: command: ["cmd", ...]
  * Lua command strings: o.bind(...), hl.exec_cmd(...), exec_once(...),
    o.launch(...) and friends
  * menu jsonc action strings: "action": "... cmd ..."

Occurrences that are only reached behind a guard (hexciri-cmd-present,
command -v, an -x test, or `|| true`) are reported as optional, never
as hard failures: they cannot produce a "command not found" popup.

Usage: cmd-scan.py [--all] ROOT...
  --all   also print guarded/optional calls as "optional<TAB>token"
Output: one token per line, sorted. Exit 0 even when nothing matches.
"""
import os
import re
import sys

TOKEN = r"(hexciri-[a-z0-9-]+)"

# Shell command position. `!` and the keywords cover `if cmd`, `then cmd`,
# `while cmd`, `! cmd`; `$(` covers command substitution.
SHELL = re.compile(
    r"(?:^|[;&|(]|\$\(|`|\b(?:then|do|else|elif|if|while|until|exec|env|timeout|return)\b|!)"
    r"[ \t]*[\"']?" + TOKEN + r"(?=[\s\"');]|$)"
)
QML_ARGV = re.compile(r"(?:execArgv|execDetached)\(\[[ \t]*\"" + TOKEN + r"\"")
QML_COMMAND = re.compile(r"\bcommand[ \t]*[:=][ \t]*\[[ \t]*\"" + TOKEN + r"\"")
LUA = re.compile(
    r"(?:o\.bind|hl\.bind|hl\.exec_cmd|hl\.exec_once|exec_cmd|exec_once|o\.launch)"
    r"\([^)]*?\"[^\"]*?" + TOKEN + r"(?=[\s\"']|$)"
)
MENU = re.compile(r"\"action\"[ \t]*:[ \t]*\"[^\"]*?" + TOKEN + r"(?=[\s\"']|$)")
PATTERNS = (SHELL, QML_ARGV, QML_COMMAND, LUA, MENU)

# Lines that name a thing rather than run it.
SKIP_LINE = ("hints+=", "hints[", "layer_rule", "window_rule", "namespace", "startswith(")
GUARD = re.compile(r"hexciri-cmd-present|command[ \t]+-v|[ \t]-x[ \t]|\|\|[ \t]*true")
COMMENT = re.compile(r"^[ \t]*(?:#|//|--|\*|/\*)")
ASSIGN_APPEND = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*\+=?\(")


def is_shellish(path):
    """SHELL command position only makes sense in shell-ish text.

    Applying it to QML/JS/Lua/Python lines turned quoted identifiers at
    line start ("hexciri-notifications-state", ...] or a namespace regex)
    into commands. Those files have their own structured patterns below.
    """
    name = os.path.basename(path)
    if name.endswith((".sh", ".bash", ".zsh", ".fish", ".jsonc")):
        return True
    if "/bin/" in path or "/hooks/" in path:
        try:
            with open(path, "rb") as handle:
                first = handle.readline(80).decode("utf-8", "ignore")
        except OSError:
            return False
        return bool(re.match(r"#!.*\b(?:ba|da|z|k|fi)?sh\b", first))
    return False


def scan(roots, show_all):
    found = {}
    for root in roots:
        if not os.path.exists(root):
            continue
        for dirpath, _dirnames, filenames in os.walk(root):
            for name in filenames:
                path = os.path.join(dirpath, name)
                try:
                    with open(path, errors="ignore") as handle:
                        lines = handle.read().splitlines()
                except OSError:
                    continue
                shellish = is_shellish(path)
                for number, line in enumerate(lines, 1):
                    stripped = line.strip()
                    if not stripped or COMMENT.match(line) or ASSIGN_APPEND.match(stripped):
                        continue
                    if any(marker in line for marker in SKIP_LINE):
                        continue
                    # `hexciri-cmd-present x` / `command -v x` makes x
                    # optional even when the call itself is next line.
                    guard_arg = re.search(
                        r"(?:hexciri-cmd-present|command[ \t]+-v)[ \t]+\"?'?" + TOKEN, line)
                    if guard_arg:
                        found[guard_arg.group(1)] = True
                    patterns = PATTERNS if shellish else PATTERNS[1:]
                    for pattern in patterns:
                        for match in pattern.finditer(line):
                            token = match.group(1)
                            if line[match.end(1):match.end(1) + 1] in (".", "_"):
                                continue
                            optional = bool(GUARD.search(line))
                            previous = found.get(token)
                            # Guarded anywhere means optional: `if
                            # hexciri-cmd-present x; then x; fi` guards
                            # the call on the next line, and a helper
                            # behind a capability check cannot pop up
                            # "command not found".
                            if previous is None:
                                found[token] = optional
                            else:
                                found[token] = previous or optional
                            _ = number
    for token in sorted(found):
        if found[token]:
            if show_all:
                print("optional\t%s" % token)
        else:
            print(token)


def main(argv):
    show_all = False
    roots = []
    for arg in argv:
        if arg == "--all":
            show_all = True
        else:
            roots.append(arg)
    if not roots:
        print("usage: cmd-scan.py [--all] ROOT...", file=sys.stderr)
        return 2
    scan(roots, show_all)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
