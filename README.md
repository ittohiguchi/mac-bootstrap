# mac-bootstrap

macOS のユーザー作成後に、開発環境を再現可能な形でセットアップするための bootstrap script を管理します。

## マシン単位のセットアップ

Homebrewの所有者がMacごとに1回だけ実行します。Homebrewが未導入の場合は、[公式のインストーラー](https://docs.brew.sh/Installation)を実行します。

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

続けて、リポジトリのルートでアプリとCLIをインストールします。

```sh
brew bundle --file ./Brewfile
```

`Brewfile`でインストールするアプリは`/Applications`に配置され、Macのユーザー間で共有されます。アプリの初回起動、ログイン、権限付与は各ユーザーが行います。

## 常設サーバー用の電源設定（任意）

Mac mini などを常時稼働させる場合だけ、管理者ユーザーがマシンごとに実行します。通常のセットアップでは実行されません。

```sh
./setup-server.sh
```

AC 電源使用時の本体の自動スリープを無効にし、稼働中に停電した場合の復電後の自動起動を有効にします。ディスプレイの消灯時間、バッテリー使用時の設定、FileVault は変更しません。変更前に表示される復元用コマンドを控えてください。

`pmset -g custom` の `AC Power:` で `sleep 0` と `autorestart 1` を確認できます。再起動後に FileVault のロック解除や Tailscale アプリへのログインが必要な場合、SSH 接続が可能になるまで現地での操作が必要です。

## ユーザー単位のセットアップ

各OSユーザーは、Macに対応するHomebrewの設定を`~/.zprofile`に追加します。

Apple Siliconの場合:

```sh
echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zprofile
eval "$(/opt/homebrew/bin/brew shellenv)"
```

Intel Macの場合:

```sh
echo 'eval "$(/usr/local/bin/brew shellenv)"' >> ~/.zprofile
eval "$(/usr/local/bin/brew shellenv)"
```

その後、ユーザーごとのOh My ZshとmacOS設定を適用します。`apply.sh`はHomebrewのインストール、更新、所有権変更、`Brewfile`の適用を行いません。既存の`~/.zshrc`は保持します。

```sh
./apply.sh
```

キーリピート速度とリピート開始までの待ち時間は、システム設定で選択できる最速値に設定されます。

Caps Lockキーは、接続中のキーボードごとにControlキーへ割り当てられます。新しいキーボードを追加した場合は、`apply.sh`をもう一度実行してください。

書類ごとに入力ソースを自動的に切り替える設定は有効になります。スペースバーを2回押したときのピリオド入力と、日本語入力時の数字の全角入力は無効になります。

## 初回ログインの案内

各ユーザーが `./apply.sh` の後に、必要に応じてターミナルで実行します。

```sh
./post-install.sh
```

1. 1Password アプリにサインインします。`y` を入力すると Chrome で拡張機能のストアページが開きます。使いたいプロファイルで追加を承認し、パスキーの保存とサインインの提案を確認します。
2. GitHub CLI が github.com の認証を確認できた場合はログインを省略します。未認証の場合は `y` で `gh auth login` を開始し、画面の指示に従ってブラウザで承認します。

各質問は Enter でスキップできます。Chrome の拡張機能の状態は自動判定しないため、導入済みならストアを開く操作を省略してください。後から同じコマンドを再実行できます。

## 開発準備

```sh
brew install gitleaks pre-commit
pre-commit install
```

全ファイルを検査する場合は、次を実行します。

```sh
pre-commit run --all-files
```
