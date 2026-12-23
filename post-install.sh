#!/bin/sh

set -eu

store_url='https://chromewebstore.google.com/detail/aeblfdkhhhdcdjpifhhbdiojplfjncoa'
result=0

confirm() {
  printf '%s [y/N] ' "$1"
  IFS= read -r answer || return 1
  case "$answer" in
    y|Y|yes|YES) return 0 ;;
    *) return 1 ;;
  esac
}

printf '%s\n' '1. 1Password と Chrome'
printf '%s\n' '1Password アプリにサインインし、普段使う Chrome プロファイルを選んでください。'
if confirm 'Chrome で 1Password の拡張機能ページを開きますか？'; then
  if ! open -a 'Google Chrome' "$store_url"; then
    printf 'Chrome で次の URL を開いてください。\n%s\n' "$store_url" >&2
    result=1
  fi
fi
printf '%s\n' '未導入なら「Chrome に追加」を選び、拡張機能のロックを解除してください。' \
  '拡張機能の「設定」→「自動入力と保存」で、パスキーの保存とサインインの提案を確認してください。'

printf '\n%s\n' '2. GitHub CLI'
if ! command -v gh >/dev/null 2>&1; then
  printf '%s\n' 'gh が見つかりません。Homebrew の PATH と Brewfile の適用状況を確認してください。' >&2
  result=1
elif gh auth status --hostname github.com --active >/dev/null 2>&1; then
  printf '%s\n' 'github.com にログイン済みです。'
elif confirm '認証を確認できませんでした。ブラウザで GitHub CLI にログインしますか？'; then
  if ! gh auth login --hostname github.com --web; then
    printf '%s\n' 'ログインできませんでした。gh auth status で状態を確認してください。' >&2
    result=1
  fi
fi

exit "$result"
