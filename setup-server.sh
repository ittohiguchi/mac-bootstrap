#!/bin/sh
set -eu

# Read only the AC profile, even when a battery or UPS is present.
ac_settings() {
  settings=$(/usr/bin/pmset -g custom) || return 1
  printf '%s\n' "$settings" | awk '
    /:$/ { ac = ($0 == "AC Power:"); next }
    ac && $1 == "sleep" { sleep = $2 }
    ac && $1 == "autorestart" { restart = $2 }
    END {
      if (sleep !~ /^[0-9]+$/ || restart !~ /^[01]$/) exit 1
      print sleep, restart
    }'
}

before=$(ac_settings) || {
  echo 'AC 電源の sleep と autorestart を取得できません。変更せず終了します。' >&2
  exit 1
}
if [ "$before" = '0 1' ]; then
  echo 'AC 電源の自動スリープは無効、停電復旧時の自動起動は有効です。'
  exit 0
fi

printf '元に戻すコマンド: sudo /usr/bin/pmset -c sleep %s autorestart %s\n' \
  "${before% *}" "${before#* }"
sudo /usr/bin/pmset -c sleep 0 autorestart 1
if ! after=$(ac_settings) || [ "$after" != '0 1' ]; then
  echo '設定を確認できませんでした。pmset -g custom で確認してください。' >&2
  exit 1
fi
echo 'AC 電源の自動スリープを無効にし、停電復旧時の自動起動を有効にしました。'
