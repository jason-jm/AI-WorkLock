# AI-Awake Lockscreen

[English](../README.md) · [简体中文](README.zh-Hans.md) · [繁體中文](README.zh-Hant.md) · **日本語** · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md)

## 画面をロックしても、AI は作業を続けます。

AI にコードの作成やテストを任せて、ちょっと席を外したいときに。AI-Awake Lockscreen は Mac とディスプレイのスリープを防ぎ、すべての画面を専用パスワードで覆います。お子さんがキーボードに触れたり、ほかの人がパソコンを操作したりしても、作業を中断されにくくなります。

**[↓ Mac 版を無料でダウンロード](https://github.com/jason-jm/AI-Awake-Lockscreen/releases/latest/download/AI-Awake-Lockscreen-universal.dmg)** · [SHA-256](https://github.com/jason-jm/AI-Awake-Lockscreen/releases/latest/download/AI-Awake-Lockscreen-universal.dmg.sha256) · [すべてのリリース](https://github.com/jason-jm/AI-Awake-Lockscreen/releases)

無料・オープンソース · MIT · macOS 13+ · Apple silicon + Intel

![AI-Awake Lockscreen のメニューとロック画面](images/ja.jpg)

## 使い方

**Keep Awake からのアップグレード**　旧版のロックを解除して終了し、「アプリケーション」から移動してから AI-Awake Lockscreen をインストールしてください。設定とアプリロックのパスワードは引き継がれます。

1. DMG を開き、**AI-Awake Lockscreen** を「アプリケーション」にドラッグして起動します。macOS 13 以降の Apple シリコン搭載 Mac と Intel Mac に対応しています。
2. メニューバーのコーヒーカップをクリックし、スイッチをオンにします。言語は macOS の設定に従います。地球儀のアイコンから変更できます。
3. AI の処理を開始し、**ロック** をクリックします。初回は 6 文字以上の専用パスワードを設定してください。Mac のログインパスワードは使わないでください。すべての画面が覆われたことを確認してから離席します。
4. 戻ったら専用パスワードを入力します。ロック前のスリープ防止設定に戻ります。

## スリープのタイミング

**自動停止** は Mac 本来のスリープ設定に戻す機能です。**スリープ予約** では、日時指定、タイマー、毎日の繰り返しを選べます。アプリは起動したままにしてください。アプリロック中は自動停止のカウントダウンが止まり、その間に時刻を迎えた予約はスキップされます。

## 続行できる作業

バックグラウンドの AI 処理、ターミナルのコマンド、ビルド、ダウンロードなどは通常続行できます。画面の表示や操作が必要な処理は止まる場合があります。蓋を閉じたときや、バッテリー残量の低下、管理ポリシーによってはスリープします。

**アプリロックは誤操作を防ぐための機能です。** 強制終了やクラッシュ、再起動で解除されます。機密情報を守るには macOS の画面ロックをお使いください。

## プライバシーと権限

アカウント不要。利用統計の収集やネットワーク通信は行いません。パスワードの検証用データは Mac のキーチェーンに保存します。通常の機能に入力の許可は不要です。**入力をシミュレート** は新規インストール時はオフです。有効にして許可すると、ロック中も選択したファンクションキーを定期的に送信します。ショートカットに割り当てたキーは避けてください。

---

[ビルドと開発への参加](../CONTRIBUTING.md) · [セキュリティと復旧](../SECURITY.md) · [ライセンス](../LICENSE)
