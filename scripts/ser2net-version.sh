#!/bin/sh
# Prints the ser2net package version (e.g. 4.6.4-r0) that Alpine installs in the given base image.
# Usage: scripts/ser2net-version.sh alpine:3.25
# Works with apk-tools v2 and v3 (Alpine 3.23+): reads the installed-package database first,
# then falls back to "apk list" and finally to "ser2net -v" (without the -rN package release).
set -eu
docker run --rm "$1" sh -c '
    apk add --no-cache ser2net >/dev/null || exit 1
    v=$(awk "/^P:ser2net\$/{f=1} f && /^V:/{print substr(\$0,3); exit}" /lib/apk/db/installed 2>/dev/null || true)
    [ -n "$v" ] || v=$(apk list --installed ser2net 2>/dev/null | sed -n "s/^ser2net-\([0-9][^ ]*\).*/\1/p" | head -n1)
    [ -n "$v" ] || v=$(ser2net -v 2>&1 | sed -n "s/.*version \([0-9][^ ]*\).*/\1/p" | head -n1)
    [ -n "$v" ] || { echo "Could not read the ser2net package version" >&2; exit 1; }
    echo "$v"
'
