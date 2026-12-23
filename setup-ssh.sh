#!/bin/sh
set -eu
umask 077

fail() {
  printf '%s\n' "$1" >&2
  exit 1
}

[ "$#" -eq 1 ] && [ -f "$1" ] || fail '使い方: ./setup-ssh.sh /path/to/client.pub'
[ -z "${SSH_CONNECTION:-}" ] || fail '接続先の Mac で直接実行してください。'
user=$(id -un)
case "$user" in
  ''|root|*[!a-zA-Z0-9._-]*) fail '通常のユーザーで実行してください。' ;;
esac

# Accept one plain public key only. Never import key options or comments.
key=$(awk '
  NF {
    if (++n > 1 || $1 !~ /^(ssh-rsa|ssh-ed25519|ecdsa-sha2-nistp(256|384|521))$/ ||
        $2 !~ /^[A-Za-z0-9+\/=]+$/) exit 1
    print $1, $2
  }
  END { if (n != 1) exit 1 }
' < "$1") || fail '接続元の公開鍵を1つだけ指定してください。'
printf '%s\n' "$key" | ssh-keygen -lf - || fail '公開鍵が不正です。'

ssh_dir="${HOME:?}/.ssh"
keys="$ssh_dir/authorized_keys"
conf=/etc/ssh/sshd_config.d/010-local-key-only.conf
[ ! -L "$ssh_dir" ] && [ ! -L "$keys" ] || fail 'シンボリックリンクは変更しません。'
[ ! -e "$keys" ] || [ -f "$keys" ] || fail 'authorized_keys が通常ファイルではありません。'
tmp=$(mktemp -d "${TMPDIR:-/tmp}/setup-ssh.XXXXXXXX")
created=no
cleanup() {
  if [ "$created" = yes ]; then
    sudo /bin/rm -f "$conf" || printf '設定を確認してください: %s\n' "$conf" >&2
  fi
  rm -rf "$tmp"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

cat > "$tmp/config" <<CONFIG
AllowUsers $user
AuthenticationMethods publickey
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
CONFIG
if [ -L "$conf" ] || { [ -e "$conf" ] && ! cmp -s "$tmp/config" "$conf"; }; then
  fail "既存設定が異なるため中止します: $conf"
fi

printf 'この Mac の SSH ログインを %s の公開鍵認証だけに限定します。\n' "$user"
printf '接続元の鍵の指紋と一致しますか？ 設定してリモートログインを有効にする場合は yes を入力してください: '
IFS= read -r answer || exit 1
[ "$answer" = yes ] || exit 0

sudo -v
sudo /usr/bin/ssh-keygen -A
if [ ! -e "$conf" ]; then
  # Create a root-owned file outside the Include glob, then link without replacing.
  stage=$(sudo /usr/bin/mktemp /etc/ssh/local-key-only.XXXXXXXX)
  if ! sudo /usr/bin/install -o root -g wheel -m 644 "$tmp/config" "$stage" ||
     ! sudo /bin/ln -h "$stage" "$conf"; then
    sudo /bin/rm -f "$stage"
    fail 'SSH 設定を作成できませんでした。'
  fi
  created=yes
  sudo /bin/rm -f "$stage"
fi

sudo /usr/sbin/sshd -t
sudo /usr/sbin/sshd -T -C "user=$user,host=localhost,addr=127.0.0.1" > "$tmp/effective"
# OpenSSH versions differ in how they capitalize directive names.
awk '/./ {print tolower($1), $2}' "$tmp/config" | sort > "$tmp/expected"
awk 'tolower($1) ~ /^(allowusers|authenticationmethods|pubkeyauthentication|passwordauthentication|kbdinteractiveauthentication|permitrootlogin)$/ {
  $1=tolower($1); print
}' "$tmp/effective" | sort > "$tmp/actual"
cmp -s "$tmp/expected" "$tmp/actual" || fail 'SSH の有効な設定が指定と異なるため中止します。'

mkdir -p "$ssh_dir"
chmod 700 "$ssh_dir"
touch "$keys"
chmod 600 "$keys"
# Do not bypass restrictions by appending an unrestricted copy of an existing key.
if ! awk -v blob="${key#* }" '
  /^[[:space:]]*#/ {next}
  {for (i=2; i<=NF; i++) if ($i == blob) seen=1}
  END {exit !seen}
' "$keys"; then
  [ ! -s "$keys" ] || printf '\n' >> "$keys"
  printf '%s\n' "$key" >> "$keys"
fi
created=no

enabled() {
  /bin/launchctl print system/com.openssh.sshd >/dev/null 2>&1
}
if ! enabled; then
  sudo /usr/sbin/systemsetup -setremotelogin on || true
fi
if ! enabled; then
  printf '%s\n' '鍵と設定は保存済みです。「システム設定」→「一般」→「共有」で「リモートログイン」をオンにし、アクセス許可を確認してください。' >&2
  open 'x-apple.systempreferences:com.apple.Sharing-Settings.extension' || true
  exit 2
fi
printf 'リモートログインは有効です。接続元で実行してください: ssh %s@<接続先IP>\n' "$user"
