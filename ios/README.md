# SwiftUI 版 TODO アプリ（ios/）

Flutter 版（`mobile/`）を Swift / SwiftUI に移植した iOS ネイティブアプリです。
画面・入力チェック・エラーメッセージ・通信の動きは Flutter 版と同じで、Spring Boot（`backend/`）の REST API を**直接**呼び出します。

| 項目 | 内容 |
|---|---|
| 言語 | Swift 6（既定のアクター分離は MainActor） |
| UI | SwiftUI（`NavigationStack`、`@Observable`） |
| 対象 | iOS 17 以降（iPhone / iPad） |
| 外部ライブラリ | なし（通信は `URLSession`、保存は `UserDefaults` とキーチェーン、写真は `PhotosPicker` と `UIImagePickerController`） |
| テスト | Swift Testing（`TodoAppTests`。Flutter 版の `logic_test.dart` と同じ内容） |

## 起動方法

バックエンドと Mailpit を起動しておきます（ルートの [README](../README.md) 参照）。

1. `ios/TodoApp.xcodeproj` を Xcode で開く
2. スキーム `TodoApp`、実行先にシミュレーターを選んで実行（⌘R）
3. 初回は接続先サーバーを入力する（シミュレーターは `http://localhost:8080`）

実機で動かすときは、Xcode の **Signing & Capabilities** で自分の Team を選び、必要なら Bundle Identifier（`com.example.TodoAppSwift`）を変えてください。
接続先には Mac の IP アドレス（例: `http://192.168.x.x:8080`）を入力します。初回接続時に「ローカルネットワーク」へのアクセスを許可してください。

コマンドラインでビルド・テストする場合:

```bash
cd ios
xcodebuild test -project TodoApp.xcodeproj -scheme TodoApp -destination 'platform=iOS Simulator,name=iPhone 16'
```

## 画面と流れ

Flutter 版と同じです（[mobile/README.md](../mobile/README.md) の図を参照）。違いは次のとおりです。

| Flutter 版 | SwiftUI 版 |
|---|---|
| サインイン後のメニューは左上のドロワー | ナビゲーションバー右上のメニュー（≡） |
| 削除・退会の確認は Material のダイアログ | iOS のアラート |
| 「クリップボードから貼り付け」ボタン | iOS の「ペースト」ボタン（`PasteButton`。毎回の貼り付け許可が不要） |
| スクロール開始でキーボードを閉じる（`ScrollStartNotification`） | `.scrollDismissesKeyboard(.immediately)` |

## ソースの構成

```
ios/
├── TodoApp.xcodeproj/            プロジェクト（フォルダー同期グループ。ファイルを足すと自動で追加される）
├── Config/Info.plist             HTTP 接続の許可（ATS）、カメラの利用目的
├── TodoApp/
│   ├── App/
│   │   ├── TodoSwiftApp.swift    エントリーポイント
│   │   ├── AppModel.swift        サービスと画面移動（Route / go / push）。Flutter 版の AppScope + Routes
│   │   └── RootView.swift        NavigationStack と画面の振り分け（サインイン必須の画面のガード）
│   ├── API/
│   │   ├── ApiClient.swift       Cookie（JSESSIONID / XSRF-TOKEN）を自前で管理、CSRF ヘッダー、403・401 時のやり直し
│   │   └── HTTPTransport.swift   URLSession による送受信（テストでは偽のサーバーに差し替え）
│   ├── Auth/AuthService.swift    接続先・サインイン・新規登録・パスワード / メールアドレス変更・退会
│   ├── Todo/
│   │   ├── TodoService.swift     /api/todos の CRUD と添付画像（取得・追加・削除）
│   │   └── PickedPhoto.swift     選んだ・撮った写真を長辺 1600px の JPEG にする
│   ├── Storage/LocalStore.swift  接続先は UserDefaults、メールアドレスとパスワードはキーチェーン
│   ├── Shared/                   入力チェック、メールの URL の読み取り、共通の画面部品、サインイン後のメニュー、
│   │                             添付画像の表示・画像の表示画面・カメラ（TodoImages.swift）
│   └── Pages/                    各画面（Flutter 版の lib/pages と 1 対 1）
└── TodoAppTests/                 FakeServer（Spring Boot の動きをまねる）とテスト
```

## 実装メモ

- Cookie は `URLSession` に任せず `ApiClient` が持ちます（Flutter 版と同じ）。サーバーを切り替えたときに前のサーバーのセッションを送らないためです。
- 画面を離れて取り消された通信（`CancellationError` / `URLError.cancelled`）はエラーとして表示しません。
- キーチェーンの項目は `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`（端末のロック解除後に読める・他の端末へは移らない）で保存します。
- `Config/Info.plist` の `NSAllowsArbitraryLoads` は開発用（HTTP の Spring Boot に接続するため）です。HTTPS で運用する場合は外してください。
