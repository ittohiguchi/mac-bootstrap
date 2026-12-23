#!/bin/sh
set -eu

repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/bootstrap-server.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
export PATH="$tmp:$PATH"
sed 's|/usr/bin/pmset|pmset|g' "$repo/setup-server.sh" > setup
cat > pmset <<'MOCK'
#!/bin/sh
[ "$*" = '-g custom' ] || exit 1
cat profile
MOCK
cat > sudo <<'MOCK'
#!/bin/sh
echo "$*" >> calls
if [ -f update ]; then cp update profile; fi
MOCK
chmod +x pmset sudo
cat > profile <<'PROFILES'
Battery Power:
 sleep 3
 autorestart 0
AC Power:
 displaysleep 10
 disksleep 10
 autorestartatconnect 0
 sleep 1
 autorestart 0
UPS Power:
 sleep 5
 autorestart 0
PROFILES
sed 's/^ sleep 1$/ sleep 0/; /AC Power:/,/UPS Power:/s/^ autorestart 0$/ autorestart 1/' profile > update
sh setup > output
grep -Fq 'sudo pmset -c sleep 1 autorestart 0' output
sh setup
test "$(cat calls)" = 'pmset -c sleep 0 autorestart 1'

rm update calls
echo 'AC Power:
 sleep 0
 autorestartatconnect 1' > profile
if sh setup > output 2>&1; then exit 1; fi
test ! -e calls
echo ' autorestart 0' >> profile
if sh setup > output 2>&1; then exit 1; fi
test -s calls
echo 'server_test: ok'
