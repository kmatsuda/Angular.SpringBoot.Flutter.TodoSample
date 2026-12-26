# Flutter 版 TODO アプリ（mobile/）

Angular 版（`frontend/`）の機能に、TODO の画像の追加・削除を加えた Flutter アプリです（Angular 版の画像は表示だけ）。Spring Boot（`backend/`）の REST API を**直接**呼び出します。

| 項目 | 内容 |
|---|---|
| Flutter | 3.50（Dart 3.14）。Material は `material_ui` パッケージを使用 |
| 対象 | iOS / Android / macOS（動作確認は iOS シミュレーター） |
| 主なパッケージ | `shared_preferences`（接続先）、`flutter_secure_storage`（メールアドレス・パスワード）、`image_picker`（写真の選択・撮影）、`intl`（日時表示） |

## 起動方法

バックエンドと Mailpit を起動しておきます（ルートの [README](../README.md) 参照）。

```bash
cd mobile
flutter pub get
flutter run            # 起動中のシミュレーター / エミュレーターで実行
```

## 画面と流れ

```
起動
 ├─ 接続先が未保存 ──▶ 接続先サーバーの設定 ──(接続できたら保存)──┐
 └─ 接続先が保存済み ─▶ 接続を確認 ─(失敗)─▶ 接続先サーバーの設定  │
                         │                                        │
                         ▼                                        ▼
            保存済みのメールアドレスとパスワードがあれば自動でサインイン
                 ├─ 成功 ─▶ TODO 画面
                 └─ なし・失敗 ─▶ サインイン画面（以降は Angular 版と同じ）
```

サインイン後の画面（TODO・パスワード変更・アカウント設定）は、Angular 版のヘッダーにあるリンクとサインアウトを、左上のメニュー（ドロワー）にまとめています。

「TODO 一覧」と「アカウント設定」は、画面下のタブでも切り替えられます（`HomePage`）。タブを切り替えても、スクロール位置と入力中の内容は残ります。残っている一覧をそのまま表示するので、TODO のタブに戻っても一覧は読み直しません。パスワード変更や TODO の新規追加・編集の画面には、タブを表示しません。

| Angular 版 | Flutter 版 |
|---|---|
| `/signin` サインイン | サインイン画面（接続先の変更リンクを追加） |
| `/signup` 新規ユーザー登録 | 新規ユーザー登録（メールアドレス → 6 桁の確認コードとパスワード） |
| `/forgot-password` パスワードの再設定 | パスワードの再設定 |
| `/reset-password` 新しいパスワードの設定 | 新しいパスワードの設定（`ResetPasswordPage`） |
| `/confirm-email` メールアドレス変更の確認 | メールアドレス変更の確認 |
| `/todos` TODO 画面 | TODO 一覧と TODO 新規追加・編集の 2 画面（[TODO の一覧と編集](#todo-の一覧と編集) を参照） |
| `/todos` のサムネイルから開く画像の拡大表示 | 画像の表示（ピンチでの拡大と削除もできる） |
| `/password` パスワード変更 | パスワード変更 |
| `/account` アカウント設定 | アカウント設定（メールアドレス変更・退会） |
| — | **接続先サーバーの設定**（Flutter 版だけ） |
| — | **メールの URL を入力**（Flutter 版だけ） |

### TODO の一覧と編集

- **一覧**: 右上の ＋ で新規追加画面、行をタップすると編集画面を開きます。完了のチェックは一覧で切り替えられます。下に引っ張るか「再読み込み」で読み直します。
- **新規追加・編集**: 「保存」で一覧に戻ります。キャンセルや戻る操作では、入力を破棄してよいか確認します。TODO の削除は編集画面で行います。

### 画像の添付

TODO 1 件に画像を 3 枚まで添付できます。

- 新規追加・編集画面のカメラボタンから「アルバム」か「カメラ」を選びます。カメラは、3 枚に達するか撮らずに閉じるまで続けて撮れます。
- 送信量を抑えるため、長辺 1600px・JPEG 品質 85 を指定して縮小します。
- サムネイルをタップすると大きく表示し、ピンチで拡大できます。削除もこの画面で行います。
- 編集画面での追加・削除は「保存」を押したときにサーバーへ反映します。一覧から開いた画像の削除は、すぐに反映します。
- TODO を保存できて画像の送信だけ失敗したときは、もう一度「保存」を押すと残りの画像を送ります。
- サーバーが受け付けるのは JPEG・PNG・HEIC・WebP・GIF で、1 枚 5MB までです（`backend/` の `TodoImageService` と `spring.servlet.multipart.*`）。
- iOS で使うカメラと写真の利用目的の文言は、`ios/Runner/Info.plist` にあります。
- macOS 版は画像の添付に未対応です（ファイル選択の権限を付けておらず、`image_picker` も macOS のカメラに標準では対応していません）。

### メールに届く URL について

新規登録は URL を使いません。メールで届く 6 桁の確認コードを新規登録画面に入力します
（iOS ではキーボードの上に届いたコードが候補として出ることがあります）。

パスワード再設定・メールアドレス変更のメールの URL は Angular 版の画面（`app.frontend-base-url`、既定は `http://localhost:4200/...`）を指しています。
Flutter 版では、その URL をコピーして「メールの URL を入力」画面に貼り付けると、URL のパス（`reset-password` / `confirm-email`）から用途を判断し、
URL 中のトークンを使って該当の画面を開きます。

## 端末に保存するもの

| 内容 | 保存先 | 保存・削除のタイミング |
|---|---|---|
| 接続先サーバーの URL | SharedPreferences | 接続できたときに保存 |
| メールアドレス（ユーザー ID） | FlutterSecureStorage（iOS / macOS はキーチェーン、Android は暗号化） | サインイン・登録完了・パスワード再設定に成功したときに保存。メールアドレス変更を確定すると新しいアドレスに更新 |
| パスワード | 同上 | 上と同じタイミングで保存。パスワード変更で更新 |

- **サインアウト**するとパスワードだけを消します（次回は自動でサインインせず、メールアドレスは入力済みで表示）。
- **退会**するとメールアドレスもパスワードも消します。
- **別のサーバーに接続し直す**と、前のサーバー用のサインイン情報を消します。
- 保存したパスワードでサインインできなかったとき（他の端末でパスワードが変わった など）は、回数制限にかからないようパスワードを消します。

## 通信の仕組み（`lib/api/api_client.dart`）

Angular 版はブラウザと HttpClient が自動で行っていることを、Flutter 版では自前で行っています。

- **Cookie**: サーバーが返す `JSESSIONID`（セッション）と `XSRF-TOKEN`（CSRF トークン）をメモリに保持し、次のリクエストで送り返します。
- **CSRF**: POST / PUT / DELETE には `X-XSRF-TOKEN` ヘッダーを付けます。トークンがまだ無いとき（起動直後・サインイン直後）は、先に `GET /api/auth/me` を呼んで受け取ります。403 のときは取り直して 1 回だけやり直します。
- **セッション切れ**: 401 が返ったら保存済みのメールアドレスとパスワードで自動的にサインインし直して、元のリクエストをやり直します。サインインし直せなければサインイン画面へ移動します（Angular 版の 401 インターセプターに相当）。
- セッションはアプリを終了すると消えます。次回の起動時は保存済みの認証情報で自動的にサインインします。

## 接続先の例

| 実行環境 | 接続先 |
|---|---|
| iOS シミュレーター / macOS | `http://localhost:8080` |
| Android エミュレーター | `http://10.0.2.2:8080` |
| 実機 | Mac の IP アドレス（例: `http://192.168.0.10:8080`）。Mac のファイアウォールで 8080 番ポートを許可 |

開発用に HTTP 通信を許可しています。本番で HTTPS だけにする場合は、次の設定を外してください。

- iOS: `ios/Runner/Info.plist` の `NSAppTransportSecurity` → `NSAllowsArbitraryLoads`
- Android: `android/app/src/main/AndroidManifest.xml` の `android:usesCleartextTraffic="true"`
- macOS: `macos/Runner/*.entitlements` に `com.apple.security.network.client`（ネットワーク利用の許可。HTTPS でも必要）

## 評価用に iOS 実機へ配布する

Xcode や `flutter run` で入れたアプリは**デバッグビルド**です。Flutter のデバッグビルドは iOS 14 以降、デバッガにつながっていないと起動できず、ホーム画面のアイコンから開くとすぐ終了します。評価用に配るときは、次のどちらかでリリースビルドを作ります。

前提:

- 署名は自動（チーム `RUSR5PPQP7`、Bundle ID `com.lisonal.todoAppFlutter`）です。有料の Apple Developer Program のチームが必要です。
- 配布用の証明書（Apple Distribution）がこの Mac になければ、初回のビルド時に Xcode が Apple アカウント上に自動で作ります。チームでの権限が Admin 以上でないと作れないので、その場合はチームの管理者に依頼してください。
- アップロードのたびにビルド番号を上げます（`pubspec.yaml` の `version: 1.0.0+1` の `+` 以降、または `--build-number`）。

### 方法 1: TestFlight（おすすめ）

評価者の端末を登録する必要がなく、配布や更新が楽です。

1. App Store Connect で Bundle ID `com.lisonal.todoAppFlutter` のアプリを登録します（初回のみ）。
2. ビルドします。

   ```bash
   cd mobile
   flutter build ipa --release --build-number=2
   ```

3. `build/ios/ipa/*.ipa` を Transporter アプリでアップロードします（または Xcode で `build/ios/archive/Runner.xcarchive` を開き、Distribute App → TestFlight）。
4. App Store Connect の TestFlight 画面で評価者をテスターに追加します。評価者は TestFlight アプリからインストールします。

社外の評価者（外部テスター）に配る場合は、Apple の簡単な審査があります。HTTP 通信をすべて許可している（`NSAllowsArbitraryLoads`）ことについて、理由を聞かれることがあります。社内のテスター（内部テスター）だけなら審査はありません。

### 方法 2: Ad Hoc（端末を指定して配布）

評価者の端末の UDID が Apple Developer に登録されている必要があります。端末を追加したら、ビルドし直してください。

```bash
cd mobile
flutter build ipa --release --export-method ad-hoc
```

できた `build/ios/ipa/*.ipa` は、Apple Configurator、Finder の端末画面へのドラッグ＆ドロップ、配布サービス（Diawi など）で端末にインストールできます。

### 評価者に伝えること

- 最初の画面で接続先のサーバーを入力します。`localhost` は使えません。Spring Boot を動かしている PC の IP アドレスを入力してください（例: `http://192.168.0.10:8080`、[接続先の例](#接続先の例) を参照）。
- 端末と PC を同じネットワークにつなぎます。初回に「ローカルネットワーク」へのアクセスを求められたら許可してください。
- 社外から使ってもらう場合は、外部から届く場所にサーバーを置く必要があります。

### fastlane で自動化する

上の手順は fastlane でまとめて実行できます（設定は `ios/Gemfile`、`ios/fastlane/`）。ビルドは `flutter build ipa` に任せ、fastlane はビルド番号の決定と TestFlight へのアップロードを担当します。

| レーン | 内容 |
|---|---|
| `adhoc` | Ad Hoc 用の ipa を `build/ios/ipa/` に作る |
| `diawi` | Ad Hoc 用の ipa を作って Diawi にアップロードし、インストール用 URL を表示する（`skip_build:true` で作成済みの ipa をそのまま使う） |
| `firebase` | Ad Hoc 用の ipa を作り、Firebase App Distribution で配布する（`skip_build:true` で作成済みの ipa をそのまま配布） |
| `beta` | TestFlight の最新のビルド番号 + 1 でビルドしてアップロードし、`TESTFLIGHT_GROUPS` のグループに配布する（空ならアップロードだけ） |

準備（初回のみ）:

1. Ruby を用意します。バージョンは `ios/.ruby-version` に書いてあります（rbenv などで使えるようにします。macOS 標準の Ruby は使えません）。fastlane は今後 Ruby 3.3 以上が必須になる予定なので、用意できたら `.ruby-version` を上げて `bundle update` してください。
2. fastlane を入れます。

   ```bash
   cd mobile/ios
   bundle install
   ```

3. シェルの設定に `export LC_ALL=en_US.UTF-8` と `export LANG=en_US.UTF-8` を入れます（ないとアップロードが失敗することがあります）。
4. TestFlight を使う場合は、App Store Connect → ユーザとアクセス → 統合 → App Store Connect API で**チームキー**（App Manager 以上）を作り、`.p8` をリポジトリの外（例: `~/.appstoreconnect/`）に置きます。`.p8` は一度しかダウンロードできません。`ios/fastlane/.env.example` を `ios/fastlane/.env` にコピーして、Key ID・Issuer ID・`.p8` のパスを書きます（`.env` と `.p8` はコミットしません）。

5. Diawi を使う場合（プラグインは `fastlane-plugin-diawireborn`。元の `fastlane-plugin-diawi` は RubyGems から削除されているため、フォーク版をバージョン固定で使っています）:
   1. Diawi のアカウントを作り、<https://dashboard.diawi.com/profile/api> で API トークンを作って `.env` の `DIAWI_TOKEN` に書きます。
   2. リンクを知っていれば誰でもダウンロードできるので、`DIAWI_PASSWORD` にインストールページのパスワードを設定することをおすすめします。
   3. インストールできるのは、ipa のプロファイルに UDID が登録された端末だけです。
6. Firebase App Distribution を使う場合（プラグイン `fastlane-plugin-firebase_app_distribution` は `ios/fastlane/Pluginfile` で入ります）:
   1. Firebase コンソールでプロジェクトに iOS アプリ（Bundle ID `com.lisonal.todoAppFlutter`）を追加し、「プロジェクトの設定 → 全般」の**アプリ ID**（`1:…:ios:…`）を `.env` の `FIREBASE_APP_ID` に書きます。
   2. 「App Distribution」を開いて利用を始め、テスターやグループを作ります。グループのエイリアスを `FIREBASE_GROUPS`、個別のテスターのメールアドレスを `FIREBASE_TESTERS` に書きます。
   3. 認証は、Google Cloud コンソールで「Firebase App Distribution 管理者」ロールのサービスアカウントを作って鍵（JSON）をリポジトリの外に置き、そのパスを `FIREBASE_SERVICE_ACCOUNT_PATH` に書きます。空にすると Firebase CLI のログイン（`firebase login`）の情報を使います。
   4. Ad Hoc なので、テスターの端末の UDID を Apple Developer に登録してからビルドします。UDID は、テスターが招待メールから端末を登録すると Firebase コンソールで確認できます。

実行:

```bash
cd mobile/ios
bundle exec fastlane adhoc
bundle exec fastlane diawi comment:"画像の添付に対応"
bundle exec fastlane firebase notes:"画像の添付に対応"
bundle exec fastlane beta
bundle exec fastlane beta changelog:"画像の添付に対応"
```

ビルドする Mac の Xcode には、チームのアカウントでサインインしておきます（署名は Xcode の自動署名を使います）。複数の Mac や CI でビルドするようになったら、証明書とプロファイルを共有する `match` の導入を検討してください。

## ディレクトリ構成

```
lib/
├── main.dart                     起動（実機用の通信・保存先を組み立てる）
├── app.dart                      MaterialApp・画面の振り分け（サインイン必須の画面のガード）
├── app_scope.dart                画面からサービスを使うための InheritedNotifier
├── routes.dart                   画面名と引数
├── startup.dart                  起動画面（接続確認 → 自動サインイン）
├── api/api_client.dart           REST API 呼び出し（Cookie・CSRF・401 の再サインイン）
├── auth/auth_service.dart        接続先・認証・アカウント API とサインイン状態
├── storage/local_store.dart      接続先・認証情報の保存
├── todo/todo.dart                TODO のモデルと API 呼び出し（画像の送受信とメモリ上のキャッシュを含む）
├── todo/photo_picker.dart        アルバムからの選択・カメラでの撮影
├── shared/                       入力チェック・メール URL の読み取り・画像の表示部品・共通部品・サインイン後の枠・画面下のタブ
└── pages/                        各画面（home_page.dart が 2 つのタブの画面を持つ）
test/
├── fake_server.dart              Spring Boot の動き（セッション・CSRF・401）をまねる偽のサーバー
├── fake_photo_picker.dart        写真アルバム・カメラの偽物
├── logic_test.dart               URL 整形・入力チェック・通信（CSRF・再サインイン・保存）のテスト
└── app_test.dart                 画面のテスト（初回起動〜TODO 登録、確認コードでの新規登録、自動サインイン、TODO の編集、画像の添付、タブの切り替え など）
```

## テスト

```bash
cd mobile
flutter analyze
flutter test
```
