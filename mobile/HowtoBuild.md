# ビルド方法（iOS / Android）

Flutter 版 TODO アプリを iOS 用・Android 用にビルドする手順です。コマンドは、特に書いていなければ `mobile/` で実行します。
TestFlight・Diawi・Firebase での配布と、fastlane の初期設定（iOS）は [README.md](README.md) を参照してください。

| 目的 | 方法 | 出力先 |
|---|---|---|
| ビルドが通るか確認する | [署名なしのビルド](#1-署名なしのビルド) | `build/ios/iphoneos/Runner.app` |
| 登録済みの iPhone に入れる | [Ad Hoc 用の ipa](#2-ad-hoc-用の-ipa署名付き) | `build/ios/ipa/todo_app.ipa` |
| Android の端末・エミュレーターに入れる | [Android 用の apk](#4-android-用の-apk) | `build/app/outputs/flutter-apk/app-release.apk` |

## 必要なもの

- Flutter 3.50（Dart 3.14）
- iOS 用: Xcode（Xcode 27.1 で確認）
- Android 用: Java 21（`JAVA_HOME` に設定）と Android SDK（[Android SDK の準備](#android-sdk-の準備)）。Android Studio は無くてもビルドできます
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

## 4. Android 用の apk

### Android SDK の準備

最初の 1 回だけ必要です。`flutter doctor` の「Android toolchain」に ✓ が付いていれば、済んでいます。

1. [Command line tools](https://developer.android.com/studio#command-line-tools-only) をダウンロードして展開し、中の `cmdline-tools` フォルダを `~/Library/Android/sdk/cmdline-tools/latest` に置きます（`latest/bin` がある形にします）。
2. ビルドに必要なものを入れます。

   ```bash
   ~/Library/Android/sdk/cmdline-tools/latest/bin/android --sdk=$HOME/Library/Android/sdk sdk install platform-tools platforms/android-36 build-tools/36.0.0 ndk/28.2.13676358
   ```

3. 「Android toolchain」に ✓ が付き、「All Android licenses accepted.」と出ることを確認します。

   ```bash
   flutter doctor -v
   ```

Gradle 本体と、残りの部品（Android Platform 35、CMake 3.22.1）は、初回のビルド時に自動で入ります。そのため、初回は数分かかります。

### ビルド

```bash
flutter build apk --release
```

デバッグ版は `flutter build apk --debug` で作ります（出力先は `build/app/outputs/flutter-apk/app-debug.apk`）。

> **注意**: 今のリリース版はデバッグ用の鍵で署名していて、アプリ ID も仮の `com.example.todo_app` です。手元の端末で試す用途に限ります。
> Google Play などで配布する前に、`android/app/build.gradle.kts` で専用の署名鍵と正式なアプリ ID を設定してください。

### エミュレーターで動かす

最初の 1 回だけ、エミュレーターと Android 16 の仮想端末を用意します（Apple シリコンの Mac の場合）。

```bash
~/Library/Android/sdk/cmdline-tools/latest/bin/android --sdk=$HOME/Library/Android/sdk sdk install emulator system-images/android-36/default/arm64-v8a
```

```bash
~/Library/Android/sdk/cmdline-tools/latest/bin/avdmanager create avd -n Pixel_API_36 -k "system-images;android-36;default;arm64-v8a" -d pixel_8
```

エミュレーターを起動し、立ち上がってからアプリを実行します。

```bash
flutter emulators --launch Pixel_API_36
```

```bash
flutter run
```

「接続先サーバーの設定」には `http://10.0.2.2:<バックエンドのポート>` を入力します。`10.0.2.2` は、エミュレーターから見た Mac 自身です。

### 実機に入れる

1. 端末（Android 7.0 以降）の開発者向けオプションで「USB デバッグ」を有効にし、Mac につなぎます。
2. apk をインストールします。

   ```bash
   ~/Library/Android/sdk/platform-tools/adb install -r build/app/outputs/flutter-apk/app-release.apk
   ```

3. 接続先には、iPhone と同じく `http://<Mac の IP アドレス>:<バックエンドのポート>` を入力します。

## うまくいかないとき

| 症状 | 確認すること |
|---|---|
| ホーム画面から起動できない | デバッグビルドは、iOS 14 以降ではホーム画面から起動できません。リリースビルドを使います |
| ipa をインストールできない | 端末の UDID が登録済みで、プロファイルに含まれているか。登録した後は ipa を作り直します |
| 署名でエラーになる | Xcode にチームのアカウントでサインインしているか |
| サーバーに接続できない | iPhone の Safari で接続先の URL を開いて応答があるか。別のアプリが同じポートを使っていないか（`lsof -nP -iTCP:8080 -sTCP:LISTEN`） |
| アイコンと起動画面の警告が出る | Flutter の初期画像のままという警告です。評価用なら問題ありませんが、公開前に差し替えます |
| `cmdline-tools component is missing` と出る（Android） | `~/Library/Android/sdk/cmdline-tools/latest/bin` があるか。無ければ [Android SDK の準備](#android-sdk-の準備) を行います |
| エミュレーターからサーバーに接続できない（Android） | 接続先が `localhost` になっていないか。`10.0.2.2` を使います |
