# ビルド方法（iOS）

Flutter 版 TODO アプリを iOS 用にビルドする手順です。コマンドは、特に書いていなければ `mobile/` で実行します。
TestFlight・Diawi・Firebase での配布と、fastlane の初期設定は [README.md](README.md) を参照してください。

| 目的 | 方法 | 出力先 |
|---|---|---|
| ビルドが通るか確認する | [署名なしのビルド](#1-署名なしのビルド) | `build/ios/iphoneos/Runner.app` |
| 登録済みの iPhone に入れる | [Ad Hoc 用の ipa](#2-ad-hoc-用の-ipa署名付き) | `build/ios/ipa/todo_app.ipa` |

## 必要なもの

- Flutter 3.50（Dart 3.14）と Xcode（Xcode 27.1 で確認）
- ipa を作る場合:
  - Xcode に、チーム `RUSR5PPQP7` のアカウントでサインインしていること（自動署名を使うため）
  - インストールする iPhone の UDID が Apple Developer に登録されていること
  - fastlane を使うなら、Ruby（`ios/.ruby-version` のバージョン）と、`ios/` での `bundle install`

## 準備

```bash
flutter pub get
```

ビルドの前に、解析とテストが通ることを確認します。

```bash
flutter analyze
```

```bash
flutter test
```

## 1. 署名なしのビルド

```bash
flutter build ios --release --no-codesign
```

署名していないので、実機には入れられません。

## 2. Ad Hoc 用の ipa（署名付き）

> **注意**: `build/ios/ipa` は作り直されます。前の ipa を残したいときは、先に別の場所へ複製してください。
> `build/` の中に置いたものは、`flutter clean` でも消えます。

fastlane を使う場合（`ios/` で実行）:

```bash
cd ios
export LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
bundle exec fastlane adhoc
```

fastlane を使わない場合（`mobile/` で実行。`adhoc` レーンが内部で実行しているコマンドと同じ）:

```bash
flutter build ipa --release --export-method ad-hoc
```

どちらも ipa を作るだけで、アップロードはしません。自動署名のため、必要に応じて Apple Developer の証明書やプロファイルが更新されることがあります。

### バージョンとビルド番号

指定しなければ、`pubspec.yaml` の `version`（`1.0.0+1` なら、バージョン 1.0.0、ビルド番号 1）を使います。
ビルド番号だけを変えるときは、次のように指定します。

```bash
bundle exec fastlane adhoc build_number:2
```

```bash
flutter build ipa --release --export-method ad-hoc --build-number=2
```

## 3. iPhone に入れる

1. iPhone（iOS 18.6 以降）を Mac につなぎます。
2. Xcode の「Window」→「Devices and Simulators」で端末を選び、`build/ios/ipa/todo_app.ipa` をドラッグします。
3. アプリを起動し、「接続先サーバーの設定」に `http://<Mac の IP アドレス>:<バックエンドのポート>` を入力します（ポートの既定は 8080）。実機では `localhost` は使えません。

Mac の IP アドレスは、次のコマンドで確認できます（Wi-Fi が `en0` の場合）。

```bash
ipconfig getifaddr en0
```

iPhone は Mac と同じネットワークにつなぎ、ローカルネットワークへのアクセスを求められたら許可します。

## うまくいかないとき

| 症状 | 確認すること |
|---|---|
| ホーム画面から起動できない | デバッグビルドは、iOS 14 以降ではホーム画面から起動できません。リリースビルドを使います |
| ipa をインストールできない | 端末の UDID が登録済みで、プロファイルに含まれているか。登録した後は ipa を作り直します |
| 署名でエラーになる | Xcode にチームのアカウントでサインインしているか |
| サーバーに接続できない | iPhone の Safari で接続先の URL を開いて応答があるか。別のアプリが同じポートを使っていないか（`lsof -nP -iTCP:8080 -sTCP:LISTEN`） |
| アイコンと起動画面の警告が出る | Flutter の初期画像のままという警告です。評価用なら問題ありませんが、公開前に差し替えます |
