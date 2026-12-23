#!/bin/sh
set -eu
repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/bootstrap-ssh.XXXXXXXX")
trap 'rm -rf "$sandbox"' EXIT
cd "$sandbox"
export HOME="$sandbox/home"
unset SSH_CONNECTION
mkdir -p "$HOME/.ssh" bin
export PATH="$sandbox/bin:$PATH"
# Run only against temporary files. Never invoke sudo or change Remote Login.
sed -e 's|/etc/ssh/sshd_config.d/010-local-key-only.conf|./local.conf|' \
    -e 's|/bin/launchctl|mock-launchctl|' "$repo/setup-ssh.sh" > setup
cat > bin/sudo <<'MOCK'
#!/bin/sh
set -eu
echo "$*" >> calls
case "$1" in
  -v|/usr/bin/ssh-keygen) ;;
  /usr/bin/mktemp) mktemp ./stage.XXXXXXXX ;;
  /usr/bin/install) cp "$8" "$9" ;;
  /bin/ln|/bin/rm) "$@" ;;
  /usr/sbin/sshd)
    [ "$2" = -T ] || exit 0
    /usr/sbin/sshd -G -f "$PWD/local.conf"
    if [ -f conflict ]; then echo 'AllowUsers other'; fi ;;
  /usr/sbin/systemsetup) [ ! -f blocked ] && touch enabled ;;
  *) exit 1 ;;
esac
MOCK
printf '#!/bin/sh\ntest -f enabled\n' > bin/mock-launchctl
printf '#!/bin/sh\ntouch opened\n' > bin/open
chmod +x bin/*

run() {
  printf '%s\n' "${2:-yes}" | sh setup "$1" > output 2>&1
}
reject() {
  if run "$1"; then echo "unexpected success: $1"; exit 1; fi
}

ssh-keygen -q -t ed25519 -N '' -f client
ssh-keygen -q -t rsa -b 3072 -N '' -f rsa
cat client.pub rsa.pub > multiple
reject multiple
reject client
echo 'ssh-rsa invalid' > bad
reject bad
run client.pub no
test ! -e calls
echo 'AllowUsers someone' > local.conf
reject client.pub
grep -qx 'AllowUsers someone' local.conf
rm local.conf

keys="$HOME/.ssh/authorized_keys"
touch conflict
reject client.pub
test ! -e local.conf
test ! -e "$keys"
rm conflict
printf 'restrict %s' "$(cat client.pub)" > "$keys"
touch blocked
code=0
run rsa.pub || code=$?
test "$code" = 2 || { cat output; exit 1; }
test -f opened
test -f local.conf
rm blocked
run rsa.pub
test -f enabled
run client.pub
test "$(wc -l < "$keys")" -eq 2
grep -Fxq "restrict $(cat client.pub)" "$keys"
grep -Fxq "$(cut -d ' ' -f1,2 rsa.pub)" "$keys"
test "$(stat -f %Lp "$keys")" = 600
test "$(stat -f %Lp "$HOME/.ssh")" = 700
test "$(grep -c systemsetup calls)" = 2
echo 'ssh_test: ok'
