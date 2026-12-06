#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
#
# defaults(1) with a property list file as the domain (a path, with or without
# the .plist extension, absolute or relative to the working directory) must
# write that file and read the value back from it.
#
# Usage: tests/defaults-path-domain.sh      Environment: DEFAULTS (default "defaults").
# Prints one PASS or FAIL line per check and exits 0 when all pass.

DEFAULTS=${DEFAULTS:-defaults}
# A Darling guest prints a "restartable ranges" line from every process; keep
# the last other line of a command's output (shell builtins only).
last() { l=; while IFS= read -r x; do case $x in "restartable ranges"*) ;; *) l=$x;; esac; done; printf '%s\n' "$l"; }
T=${TMPDIR:-/tmp}/defaults-path-domain.$$
mkdir -p "$T" || exit 2
fail=0
chk() {
	if [ "$1" = "$2" ]; then echo "PASS: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi
}

$DEFAULTS write "$T/x" key value >/dev/null 2>&1
chk "$?" 0 "write to a path without extension exits 0"
test -f "$T/x.plist"
chk "$?" 0 "write to a path without extension creates x.plist"
chk "$($DEFAULTS read "$T/x" key 2>/dev/null | last)" value "read the key back by the same path"

$DEFAULTS write "$T/y.plist" n -int 5 >/dev/null 2>&1
test -f "$T/y.plist"
chk "$?" 0 "write to a path with the .plist extension creates y.plist"
chk "$($DEFAULTS read "$T/y.plist" n 2>/dev/null | last)" 5 "read the integer back by the path with the extension"
test -f "$T/y.plist.plist"
chk "$?" 1 "the extension is not doubled"

(cd "$T" && $DEFAULTS write ./z k v >/dev/null 2>&1; test -f "$T/z.plist")
chk "$?" 0 "write to a path relative to the working directory creates z.plist"
(cd "$T" && test "$($DEFAULTS read ./z k 2>/dev/null | last)" = v)
chk "$?" 0 "read the key back by the relative path"

rm -rf "$T"
exit $fail
