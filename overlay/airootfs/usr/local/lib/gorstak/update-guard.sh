# Shared checks for the GorstakOS updater. Source from Bash.
gorstak_has_user_session() {
  local sessions id class
  sessions=$(loginctl list-sessions --no-legend --no-pager) || return 0
  while read -r id _; do
    [[ -n $id ]] || continue
    class=$(loginctl show-session "$id" -p Class --value) || return 0
    case $class in user|user-early|user-light|user-early-light) return 0 ;; esac
  done <<< "$sessions"
  return 1
}

# Verify the installed executables can resolve their shared libraries. This
# does not launch a browser or test extensions in a graphical session.
gorstak_app_health() {
  local binary output
  for binary in "$@"; do
    [[ -x $binary ]] || { echo "Missing executable: $binary" >&2; return 1; }
    output=$(ldd "$binary" 2>&1) || { echo "$output" >&2; return 1; }
    if grep -q 'not found' <<< "$output"; then
      echo "$output" >&2
      return 1
    fi
  done
}

# Print name, old version, new version. A dash denotes an added/removed package.
gorstak_package_changes() {
  awk '
    NR == FNR { old[$1] = $2; next }
    { seen[$1] = 1; if (!($1 in old)) print $1, "-", $2;
      else if (old[$1] != $2) print $1, old[$1], $2 }
    END { for (name in old) if (!(name in seen)) print name, old[name], "-" }
  ' "$1" "$2"
}

# Only application-only changes can be automatically downgraded. Never
# downgrade the kernel, core libraries, or an incomplete package transaction.
gorstak_rollback_candidate() {
  local name old new count=0
  while read -r name old new; do
    [[ -n $name ]] || continue
    ((count+=1))
    [[ $old != - && $new != - ]] || return 1
    case $name in
      chromium|pamac-aur|libpamac-aur|pamac|libpamac|pamac-gtk|pamac-cli) ;;
      *) return 1 ;;
    esac
  done < "$1"
  (( count > 0 ))
}
