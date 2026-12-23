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

## SSH で別の Mac から接続する（任意）

接続先の Mac で、SSH ログインを現在のユーザーの公開鍵認証だけに限定します。ほかのユーザー、root、パスワード、キーボード対話式認証での SSH ログインはできなくなります。共有マシンや独自の SSH 設定がある場合は、影響を確認してください。`apply.sh` からは自動実行されません。

1. **接続元**で公開鍵の指紋を確認し、公開鍵だけを AirDrop などで接続先の「ダウンロード」に送ります。既存の RSA 鍵なら `id_rsa.pub` を使えます。秘密鍵は接続元に残してください。

   ```sh
   ssh-keygen -lf ~/.ssh/id_ed25519.pub
   ```

2. **接続先**でログインを許可するユーザーとして、ローカルのターミナルで実行します。表示された指紋が接続元と一致したら `yes` を入力し、管理者認証を行います。

   ```sh
   ./setup-ssh.sh ~/Downloads/id_ed25519.pub
   ```

   `~/.ssh/authorized_keys` の既存の鍵と制限は保持します。同じ鍵は重複登録しません。`/etc/ssh/sshd_config.d/010-local-key-only.conf` が異なる内容なら中止します。

3. **接続先**で自動的に有効にできなかった場合（終了コード 2）は、「システム設定」→「一般」→「共有」→「リモートログイン」をオンにします。「アクセスを許可」に対象ユーザーが含まれていることも確認してください。ホスト鍵の指紋は次のコマンドで確認できます。

   ```sh
   ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
   ```

4. **接続元**で接続先のユーザー名と IP アドレスを指定し、初回は表示されたホスト鍵の指紋を照合します。以下は Tailscale を使う場合の例です。RSA 鍵なら `-i ~/.ssh/id_rsa` に読み替えてください。

   ```sh
   ssh -o HostKeyAlgorithms=ssh-ed25519 -i ~/.ssh/id_ed25519 ユーザー名@接続先のTailscale_IP
   ```

この設定は接続元を Tailscale に限定しません。リモートログインを停止する場合は「共有」でオフにしてください。

## 開発準備

```sh
brew install gitleaks pre-commit
pre-commit install
```

全ファイルを検査する場合は、次を実行します。

```sh
pre-commit run --all-files
```
