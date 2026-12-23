#!/bin/sh

set -eu

repo_dir=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
mock_bin=$(mktemp -d "${TMPDIR:-/tmp}/post-install.XXXXXX")
trap 'rm -rf -- "$mock_bin"' EXIT
export CALLS="$mock_bin/calls"

cat > "$mock_bin/gh" <<'MOCK'
#!/bin/sh
echo "gh $*" >> "$CALLS"
case "$*" in
  'auth status --hostname github.com --active') exit "$AUTH_STATUS" ;;
  'auth login --hostname github.com --web') exit "${LOGIN_STATUS:-0}" ;;
  *) exit 2 ;;
esac
MOCK
cat > "$mock_bin/open" <<'MOCK'
#!/bin/sh
echo "open $*" >> "$CALLS"
exit "${OPEN_STATUS:-0}"
MOCK
chmod +x "$mock_bin/gh" "$mock_bin/open"

run_setup() {
  : > "$CALLS"
  printf '%b' "$1" | PATH="$mock_bin" "$repo_dir/post-install.sh" > "$mock_bin/output" 2>&1
}

status_call='gh auth status --hostname github.com --active'
login_call='gh auth login --hostname github.com --web'
store_call='open -a Google Chrome https://chromewebstore.google.com/detail/aeblfdkhhhdcdjpifhhbdiojplfjncoa'

export AUTH_STATUS=0
run_setup 'n\ny\n'
test "$(cat "$CALLS")" = "$status_call"

export AUTH_STATUS=1
run_setup '\n\n'
test "$(cat "$CALLS")" = "$status_call"
run_setup 'y\ny\n'
test "$(cat "$CALLS")" = "$store_call
$status_call
$login_call"

if OPEN_STATUS=1 run_setup 'y\ny\n'; then exit 1; fi
grep -Fxq "$login_call" "$CALLS"
if LOGIN_STATUS=1 run_setup 'n\ny\n'; then exit 1; fi
rm "$mock_bin/gh"
if run_setup ''; then exit 1; fi
grep -Fq 'gh が見つかりません' "$mock_bin/output"

echo 'post_install_test: ok'
