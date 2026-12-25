# Angular + Spring Boot + SQLite CRUD サンプル

ユーザーごとに TODO を登録・一覧・更新・削除できる CRUD アプリです。
メールアドレスによるユーザー登録（6 桁の確認コード）、サインイン、パスワード変更・再設定、メールアドレス変更、退会に対応し、
サインイン失敗やメール送信の回数制限、期限切れデータの定期削除も備えています。

| 層 | 技術 |
|---|---|
| フロントエンド | Angular 21（standalone / signals / Reactive Forms / Router） |
| モバイル | Flutter 3.50（iOS / Android / macOS。Spring Boot と直接通信。詳しくは [mobile/README.md](mobile/README.md)） |
| iOS ネイティブ | Swift 6 / SwiftUI（iOS 17 以降。Flutter 版を移植したもの。詳しくは [ios/README.md](ios/README.md)） |
| バックエンド | Spring Boot 4.2（Spring Web MVC / Spring Data JPA / Bean Validation / Spring Security / Spring Mail） |
| DB | SQLite（`sqlite-jdbc` + Hibernate `SQLiteDialect`） |
| メール（開発用） | [Mailpit](https://mailpit.axllent.org/)（SMTP: `localhost:1025`、受信箱: http://localhost:8025） |

## 画面と流れ

```
サインイン (/signin) ──「新規ユーザー登録はこちら」──▶ 新規ユーザー登録 (/signup)
   │  └─「パスワードを忘れた方はこちら」─▶ パスワードの再設定 (/forgot-password)
   │                                          │ 再設定メール → 新しいパスワードの設定 (/reset-password?token=...)
   │                                          └─ 設定すると自動でサインイン → TODO 画面
   │                                                     │ メールアドレスを入力
   │                                                     ▼
   │                                            確認メール（6 桁の確認コード）
   │                                                     │ 同じ画面で確認コードと
   │                                                     │ パスワード（2 回）を入力
   │                                                     ▼ → 自動でサインイン
   ▼                                                     ▼
TODO 画面 (/todos)  ◀─────────────────────────────────────┘
   │ ヘッダー: 「パスワード変更」「アカウント設定」リンク / サインアウト
   ├─▶ パスワード変更 (/password)
   └─▶ アカウント設定 (/account)
          ├─ メールアドレス変更 → 新アドレスに確認メール → 確認画面 (/confirm-email?token=...) で確定
          └─ 退会（パスワード + 確認チェック）→ サインイン画面へ
```

- 未サインインで `/todos` などを開くとサインイン画面へ移動し、サインイン後に元の画面へ戻ります。
- 新規登録は、メールで届く 6 桁の確認コードを登録画面に入力して完了します（スマホでもメールのリンクを開かずに済むように）。
  確認コードの有効期限は 30 分で、1 回だけ使えます。5 回間違えるとそのコードは無効になり、「確認コードを再送する」で新しいコードを受け取ります。再送すると古いコードは無効になります。
  間違ったコード・期限切れ・未登録のアドレスは、登録の有無を推測されないようにすべて同じエラーになります。
- 登録済みのアドレスで新規登録すると、画面には同じ「送信しました」を表示し、メールで「登録済みです」と知らせます（画面から登録の有無を推測されないようにするため）。
- パスワード: 8〜64 文字の半角英数記号で、英字と数字を両方含む。
- パスワードを変更・再設定すると、他のブラウザや端末でのサインインは解除されます（変更したブラウザはそのまま）。お知らせメールも届きます。
- パスワード再設定メールは有効なユーザーにだけ送りますが、画面は登録の有無にかかわらず同じ表示です。URL の有効期限は 1 時間です。
- メールアドレス変更は、新しいアドレス宛ての確認 URL を開いて「変更を確定する」を押すまで反映されません（有効期限 24 時間）。古いアドレスにも通知が届きます。
- 退会すると、ユーザー・TODO・トークンをすべて削除し、どのブラウザでもサインアウトされます。同じアドレスで登録し直せます。

### 試行回数の制限

| 対象 | 上限（既定値） | 超えたとき |
|---|---|---|
| サインイン失敗（メールアドレスごと） | 15 分間に 5 回 | 15 分間はサインインできない（429） |
| サインイン失敗（IP アドレスごと） | 15 分間に 50 回 | 同上 |
| 確認メール（宛先ごと。新規登録・パスワード再設定・メールアドレス変更の合計） | 1 時間に 3 通 | 429 |
| 確認メールの依頼（IP アドレスごと） | 1 時間に 20 回 | 429 |

値は `application.properties` の `app.rate-limit.*` で変えられます。回数はメモリ上で数えるため、再起動でリセットされ、複数台構成では台ごとに数えます。
開発時は Angular の開発サーバー経由になるため、IP アドレスはすべて `127.0.0.1` になります。

### 定期削除（毎時 0 分）

- 期限切れ・使用済みのトークン
- 確認コードの期限が切れたまま（または入力ミスで無効になったまま）、登録を完了していないユーザー
- 試行回数制限の古い記録（メモリ）

実行間隔は `app.cleanup.cron` で変えられます。

## ディレクトリ構成

```
.
├── backend/                     Spring Boot (port 8080)
│   ├── pom.xml
│   └── src/main/java/com/example/backend/
│       ├── BackendApplication.java
│       ├── config/
│       │   ├── SecurityConfig.java           認証・CSRF・アクセス制御
│       │   ├── CsrfCookieFilter.java         XSRF-TOKEN Cookie を毎回発行
│       │   ├── AppProperties.java            app.* 設定
│       │   ├── WebConfig.java                CORS 設定
│       │   └── GlobalExceptionHandler.java   エラー応答 {"errors": [...]} の整形
│       ├── common/ApiException.java          メッセージ付きエラー
│       ├── user/
│       │   ├── AppUser.java                  ユーザー（users テーブル）
│       │   ├── UserToken.java                メールで送る URL のトークン（user_tokens テーブル）
│       │   ├── TokenPurpose.java             トークンの用途（新規登録の確認コード / パスワード再設定 / メールアドレス変更）
│       │   └── *Repository.java
│       ├── security/
│       │   ├── SessionManager.java           セッションへのサインイン・更新・破棄
│       │   ├── SessionValidationFilter.java  退会・パスワード変更で無効になったセッションを検出
│       │   ├── RateLimiter.java              回数を数える（メモリ上）
│       │   └── RequestThrottle.java          サインイン・メール送信の回数制限
│       ├── cleanup/CleanupJob.java           定期削除
│       ├── auth/
│       │   ├── AuthController.java           認証 API（サインイン前）
│       │   ├── AccountController.java        アカウント API（パスワード・メールアドレス変更、退会）
│       │   ├── AccountService.java           登録（確認コード）・有効化・パスワード変更 / 再設定・メールアドレス変更・退会
│       │   ├── AppUserDetailsService.java    サインイン時のユーザー読み込み
│       │   ├── AuthUser.java                 セッションに保存する Principal
│       │   └── AuthDtos.java                 リクエスト / レスポンス
│       ├── mail/MailService.java             各種メール送信
│       └── todo/                             TODO（ユーザーごと）
├── mobile/                      Flutter（Angular 版と同じ機能。接続先の設定・サインイン情報の端末保存付き）
├── ios/                         Swift / SwiftUI（Flutter 版と同じ機能・同じ動きの iOS ネイティブ版）
└── frontend/                    Angular (port 4200)
    ├── proxy.conf.json          /api → localhost:8080 へ転送
    └── src/app/
        ├── app.ts / app.html / app.css       画面の枠（ヘッダー + router-outlet）
        ├── app.routes.ts                     ルーティング
        ├── auth/                             AuthService / ガード / 401 インターセプター
        ├── shared/                           エラーメッセージ・パスワード入力チェック
        ├── pages/
        │   ├── signin/                       サインイン
        │   ├── signup/                       新規ユーザー登録（メールアドレス → 確認コードとパスワード）
        │   ├── forgot-password/              パスワードの再設定（メール送信）
        │   ├── reset-password/               新しいパスワードの設定（パスワード再設定メールの URL から開く）
        │   ├── todos/                        TODO 画面
        │   ├── change-password/              パスワード変更
        │   ├── account/                      アカウント設定（メールアドレス変更・退会）
        │   └── confirm-email/                メールアドレス変更の確認
        └── todo/                             TodoService / モデル
```

## 必要なもの

- **JDK 21 以上**（例: `brew install openjdk@21`。keg-only なので `JAVA_HOME` を設定してください）
  ```bash
  export JAVA_HOME=/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home
  ```
- **Node.js 22.12 以上**（npm 付属）
- **Mailpit**（確認メールの受信用）
  ```bash
  brew install mailpit
  ```
- Maven は不要（`./mvnw` が自動で取得します）

## 起動方法

### 1. Mailpit

```bash
mailpit
```

http://localhost:8025 が受信箱です。アプリが送ったメールはすべてここに届きます（外部には送信されません）。

### 2. バックエンド（別ターミナル）

```bash
cd backend
./mvnw spring-boot:run
```

> `./mvnw` が `wget: Bad CPU type in executable` で失敗する場合は、古い Intel 版の wget が残っています。
> `brew install wget`（arm64 版）で入れ直してください。

初回起動時に `backend/todo.db`（SQLite ファイル）が作成され、テーブルは JPA が自動生成します（`ddl-auto=update`）。

### 3. フロントエンド（別ターミナル）

```bash
cd frontend
npm install   # 初回のみ
npm start
```

ブラウザで http://localhost:4200 を開き、「新規ユーザー登録はこちら」から登録します。

### 4. Flutter 版（任意、別ターミナル）

```bash
cd mobile
flutter pub get
flutter run
```

初回起動時に接続先サーバー（iOS シミュレーターなら `http://localhost:8080`）を入力します。
新規登録はメールの 6 桁の確認コードをアプリに入力して完了します。パスワード再設定・メールアドレス変更のメールに届く URL は Angular 版の画面を指すので、
Flutter 版ではアプリの「メールの URL を入力」画面に貼り付けて使います。
詳しくは [mobile/README.md](mobile/README.md) を参照してください。

### 5. SwiftUI 版（任意）

`ios/TodoApp.xcodeproj` を Xcode で開いて実行します（スキーム `TodoApp`）。使い方は Flutter 版と同じです。
詳しくは [ios/README.md](ios/README.md) を参照してください。

### ポートが使用中のとき

8080（バックエンド）、1025・8025（Mailpit）を別のアプリや Docker コンテナが使っていると、起動に失敗したり、別のアプリにつながったりします。
使用中かどうかは、次のコマンドで確認できます（何も表示されなければ空いています）。

```bash
lsof -nP -iTCP:8080 -iTCP:1025 -iTCP:8025 -sTCP:LISTEN
```

使用中のポートは、設定ファイルを変えずに起動時の指定で変更できます。次は、バックエンドを 8081、Mailpit を 1026（SMTP）と 8026（受信箱）にする例です。

```bash
mailpit --smtp 127.0.0.1:1026 --listen 127.0.0.1:8026
```

```bash
cd backend
SERVER_PORT=8081 SPRING_MAIL_PORT=1026 ./mvnw spring-boot:run
```

バックエンドのポートを変えたら、接続する側も合わせます。

| 対象 | 変えるところ |
|---|---|
| Flutter 版・SwiftUI 版 | アプリの接続先サーバー（例: `http://localhost:8081`） |
| Angular 版 | `frontend/proxy.conf.json` の `target`（コミットしないよう注意） |
| mitmweb | 転送先を `reverse:http://localhost:8081` にする。確認画面の既定も 8081 なので、`--web-port 8082` などを付けてずらす |

### 本番の SMTP サーバーを使う場合

`backend/src/main/resources/application.properties` の `spring.mail.*` を書き換えます（認証情報は環境変数で渡してください）。
メール本文の URL は `app.frontend-base-url` を基点に作られます。

```properties
spring.mail.host=smtp.example.com
spring.mail.port=587
spring.mail.username=${MAIL_USERNAME}
spring.mail.password=${MAIL_PASSWORD}
spring.mail.properties.mail.smtp.auth=true
spring.mail.properties.mail.smtp.starttls.enable=true
app.frontend-base-url=https://todo.example.com
app.mail-from=no-reply@example.com
```

## テーブル

| テーブル | 主な列 | 内容 |
|---|---|---|
| `users` | `id`, `email`（一意・小文字）, `password_hash`（`{bcrypt}...`、有効化前は NULL）, `enabled`, `session_version`, `created_at`, `updated_at` | ユーザー。`session_version` はパスワード変更・再設定で 1 増え、古いセッションを無効にする |
| `user_tokens` | `id`, `user_id`, `purpose`（`ACTIVATION` / `PASSWORD_RESET` / `EMAIL_CHANGE`）, `token_hash`（SHA-256）, `new_email`, `expires_at`, `used_at` | メールで送る URL。トークン本体は保存せずハッシュのみ。`new_email` はメールアドレス変更のときだけ |
| `todos` | 既存の列 + **`user_id`（NOT NULL）** | TODO。`user_id` の持ち主だけが参照・更新・削除できる |

> Hibernate の SQLite 方言は外部キー制約を DDL に出力しないため、`user_id` の整合性はアプリ側で保証しています。
> 以前のバージョンで作った `todo.db`（`activation_tokens` テーブルがあるもの、`todos.user_id` が無いもの）は、列が足りないため削除して作り直してください。
>
> `users.session_version` の型は `int` と明示しています。`integer` 型の列が `id` より前に並ぶと、Hibernate の SQLite 方言が
> `id` 列の型を出力しなくなり、SQLite の自動採番が効かなくなるためです（[AppUser.java](backend/src/main/java/com/example/backend/user/AppUser.java) のコメント参照）。

## REST API

### 認証（`/api/auth`）

| メソッド | パス | サインイン | 内容 |
|---|---|---|---|
| POST | `/api/auth/register` | 不要 | 新規登録（6 桁の確認コードをメールで送信。送り直しも同じ）。`{"email"}` |
| POST | `/api/auth/activate` | 不要 | 確認コード + パスワード設定 → 有効化してサインイン。`{"email","code","password","passwordConfirm"}` |
| POST | `/api/auth/password-reset/request` | 不要 | パスワード再設定メール送信。`{"email"}` |
| GET | `/api/auth/password-reset/{token}` | 不要 | 再設定 URL の確認。`{"email"}` を返す |
| POST | `/api/auth/password-reset` | 不要 | 新しいパスワードを設定 → サインイン。`{"token","password","passwordConfirm"}` |
| POST | `/api/auth/login` | 不要 | サインイン。`{"email","password"}`。失敗が続くと 429 |
| POST | `/api/auth/logout` | 必要 | サインアウト（204） |
| GET | `/api/auth/me` | 不要 | サインイン中のユーザー。未サインインなら 204 |

### アカウント（`/api/account`）

| メソッド | パス | サインイン | 内容 |
|---|---|---|---|
| PUT | `/api/account/password` | 必要 | パスワード変更。`{"currentPassword","newPassword","newPasswordConfirm"}` |
| PUT | `/api/account/email` | 必要 | メールアドレス変更（新アドレスに確認メール）。`{"newEmail","currentPassword"}` |
| GET | `/api/account/email/confirm/{token}` | 不要 | 変更 URL の確認。変更後のアドレス `{"email"}` を返す |
| POST | `/api/account/email/confirm` | 不要 | メールアドレス変更を確定。`{"token"}` |
| POST | `/api/account/withdraw` | 必要 | 退会。`{"currentPassword"}` |

### TODO（`/api/todos`、すべてサインイン必要・自分の TODO のみ）

| メソッド | パス | 内容 |
|---|---|---|
| GET | `/api/todos` | 一覧取得（新しい順） |
| GET | `/api/todos/{id}` | 1 件取得（他人の TODO は 404） |
| POST | `/api/todos` | 登録 |
| PUT | `/api/todos/{id}` | 更新 |
| DELETE | `/api/todos/{id}` | 削除 |

### 認証の仕組み

- サインイン状態はサーバーのセッション（`JSESSIONID` Cookie、HttpOnly）で管理します。
- CSRF 対策として、サーバーが `XSRF-TOKEN` Cookie を発行し、Angular の `HttpClient` が POST / PUT / DELETE に `X-XSRF-TOKEN` ヘッダーを自動で付けます。
  そのため curl で直接 API を呼ぶ場合は、Cookie とヘッダーの両方を付ける必要があります。
- サインイン時はセッション ID と CSRF トークンを作り直します（セッション固定攻撃対策）。
- リクエストごとに DB のユーザーを確認し、退会済み・パスワード変更前のセッションは破棄します（`SessionValidationFilter`）。
- 未サインインで保護された API を呼ぶと 401 を返し、Angular がサインイン画面へ移動させます。

## 通信内容の確認（mitmweb）

Flutter 版・SwiftUI 版（実機・シミュレーター）と Spring Boot の間の HTTP 通信は、[mitmproxy](https://mitmproxy.org/) の `mitmweb` を間に挟むと、ブラウザで 1 件ずつ確認できます。
mitmweb をリバースプロキシとして動かすので、iPhone 側でプロキシを設定する必要はなく、アプリの接続先のポートを変えるだけで済みます。

```
iPhone / シミュレーター ──▶ Mac:8888 (mitmweb) ──▶ localhost:8080 (Spring Boot)
                                  │
                                  └─ ブラウザで http://127.0.0.1:8081 を開いて確認
```

### 1. インストール

```bash
brew install mitmproxy
```

### 2. 起動（Spring Boot を起動したまま、別ターミナル）

```bash
mitmweb --mode reverse:http://localhost:8080 --listen-host 0.0.0.0 -p 8888
```

- mitmweb の待ち受けポートの既定値は 8080 で Spring Boot とぶつかるため、`-p 8888` で変えています。
- 起動するとターミナルに `http://127.0.0.1:8081/?token=...` が表示されます。確認画面はトークン付きのこの URL で開きます。

### 3. アプリの接続先を mitmweb に向ける

アプリの接続先サーバーの設定画面で、ポートを `8888` にします。

| 実行環境 | 接続先 |
|---|---|
| iOS シミュレーター・macOS | `http://localhost:8888` |
| iPhone 実機 | `http://<Mac の IP アドレス>:8888`（`ipconfig getifaddr en0` で調べる） |

- 実機の場合は、iPhone と Mac を同じ Wi-Fi に接続してください。
- macOS のファイアウォールが有効な場合は、mitmweb（Python）の受信接続を許可してください。
- 確認が終わったら、接続先のポートを `8080` に戻してください。

### 4. 確認できる内容

- リクエスト・レスポンスのヘッダー（`Cookie` / `Set-Cookie` / `X-XSRF-TOKEN` など）
- JSON の本文（整形して表示）
- 画像添付の multipart の各パートと、画像レスポンスのプレビュー
- ステータスコードと所要時間

> mitmweb 経由のリクエストは、Spring Boot からは送信元が `127.0.0.1` に見えます。
> そのため、IP アドレスごとの試行回数制限は、mitmweb を通るすべての端末の合計で数えられます。

## テスト

```bash
cd backend && ./mvnw test      # テストは target/test-todo.db を使用。メール送信はモック
cd frontend && npm test
cd mobile && flutter test
cd ios && xcodebuild test -project TodoApp.xcodeproj -scheme TodoApp -destination 'platform=iOS Simulator,name=iPhone 16'
```

## 本番運用で検討すること

- 試行回数の記録はメモリ上にあるため、複数台構成や再起動をまたいで数えるには Redis などの共有ストアに置き換える
- リバースプロキシの後ろに置く場合は、`server.forward-headers-strategy` を設定して実際のクライアント IP で数える
- セッションもメモリ上にあるため、複数台構成では Spring Session（Redis / JDBC）などで共有する
- メールアドレス変更では、他の人が使用中のアドレスかどうかがエラーで分かる（パスワード入力が必要なため許容している）
