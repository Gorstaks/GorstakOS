#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source overlay/airootfs/usr/local/lib/gorstak/update-guard.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

printf 'chromium 1\npamac-aur 2\nglibc 3\n' > "$tmp/before"
printf 'chromium 2\npamac-aur 3\nglibc 3\n' > "$tmp/after"
gorstak_package_changes "$tmp/before" "$tmp/after" > "$tmp/changes"
gorstak_rollback_candidate "$tmp/changes"
printf 'glibc 3 4\n' >> "$tmp/changes"
if gorstak_rollback_candidate "$tmp/changes"; then exit 1; fi
printf 'chromium - 1\n' > "$tmp/changes"
if gorstak_rollback_candidate "$tmp/changes"; then exit 1; fi
printf 'chromium 1 -\n' > "$tmp/changes"
if gorstak_rollback_candidate "$tmp/changes"; then exit 1; fi

loginctl() {
  case $1 in
    list-sessions) echo '3 1000 alice seat0' ;;
    show-session) echo user ;;
  esac
}
gorstak_has_user_session
loginctl() { return 1; }
gorstak_has_user_session
loginctl() {
  case $1 in
    list-sessions) echo '3 1000 greeter seat0' ;;
    show-session) echo greeter ;;
  esac
}
if gorstak_has_user_session; then exit 1; fi
echo "Update guard tests passed"
