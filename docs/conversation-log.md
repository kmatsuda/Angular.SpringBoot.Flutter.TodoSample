# Angular + Spring Boot + SQLite CRUD サンプル 作成記録

作成日: 2026-12-07 〜 2026-12-08

---

## 1. サンプルプロジェクトの作成

### 質問

現在のディレクトリに フロントエンドに Angular バックエンドに Spring Boot い DBに SQLite を使った 簡単な CRUD 機能を持った サンプルコード、プロジェクト を作成してください

### 作業内容

- 環境を確認したところ、JDK は Intel 用の 7 と 8 しかなく、Apple Silicon では起動できなかった（`Bad CPU type`）。Maven と Angular CLI も未インストールだった。
- Spring Initializr でバックエンドの雛形を生成した（Spring Boot 4.2.0、Java 21、Web MVC / Data JPA / Validation）。
- SQLite 用に `sqlite-jdbc` と `hibernate-community-dialects` を追加し、Entity / Repository / Service / Controller / CORS / エラー処理を実装した。
- Angular 22 は Node.js 22.22 以上が必要で、手元の Node.js は 22.15 だったため、Angular 21 で雛形を生成した。
- TODO の CRUD 画面（フォームと一覧）、API 呼び出しのサービス、`/api` の転送設定（`proxy.conf.json`）を作成した。
- フロントエンドのビルドとテストが通ることを確認し、README を作成した。

### 回答

Angular + Spring Boot + SQLite の TODO 管理 CRUD サンプルを作成しました。フロントエンドはビルドとテストが通っています。**バックエンドはまだ一度もコンパイル・起動していません。**この Mac には Spring Boot に必要な JDK 17 以上が入っていないためです。

**構成**

- **バックエンド** `backend/`：Spring Boot 4.2 と Java 21 で作成。SQLite には `sqlite-jdbc` と Hibernate の SQLite 用設定で接続します。初回起動時に `backend/todo.db` が作られ、テーブルも自動で作成されます。API は `/api/todos` に一覧・取得・登録・更新・削除の 5 つです。
- **フロントエンド** `frontend/`：1 画面に登録・編集フォームと一覧表を置きました。完了チェックの切り替えと削除（確認ダイアログ付き）もできます。`proxy.conf.json` で `/api` へのリクエストを `localhost:8080` に転送します。
- **README.md**：起動方法、API 一覧、curl でのリクエスト例。

**最新版を使っていない点**：Angular は最新の 22 ではなく 21 にしました（22 は Node.js 22.22 以上が必要なため）。

---

## 2. JDK 21 のインストールと動作確認

### 質問

はい、JDK 21 をインストールして動作確認してください

### 作業内容

- `brew install openjdk@21` で OpenJDK 21.0.13 をインストールした。
- `./mvnw` が失敗した。`/usr/local/bin/wget` が古い Intel 用で動かないことが原因だったため、`/usr/local/bin` を PATH から外して実行した。
- `pom.xml` の親バージョンが `4.2.0.RELEASE` になっていて Maven で解決できなかったため、`4.2.0` に修正した。
- 2 つのサーバーを起動し、ブラウザで登録・一覧・編集・完了の切り替え・削除を確認した。
- 見つかった問題を修正した（下記）。API の結合テスト `TodoControllerTests` を追加した。

### 回答

JDK 21 をインストールし、バックエンドとフロントエンドを起動して、ブラウザから登録・一覧・編集・削除がすべて動くことを確認しました。バックエンドを再起動してもデータが残り、`backend/todo.db` に保存されていることも確認済みです。

**画面と API で確認したこと**

- タイトルが空のまま登録するとエラーメッセージが出る
- 2 件登録すると一覧に表示される
- 編集でタイトルを変え、完了にできる
- 一覧のチェックで完了を切り替えられる
- 削除するとデータベースからも消える
- 存在しない ID を指定すると 404、入力エラーは 400 とエラーメッセージが返る

**テスト**：バックエンド 3 件、フロントエンド 1 件、すべて成功。

**確認中に見つけて直した問題**

1. **バックエンドがビルドできなかった**：Spring Boot のバージョンが `4.2.0.RELEASE` という存在しない名前になっていたため、`4.2.0` に修正。
2. **入力エラーのメッセージが返らなかった**：`completed` を省略したリクエストが入力チェックの前に失敗していた。省略時は「未完了」として扱うよう修正。
3. **テスト用 DB が途中で消えた**：メモリ上の SQLite がテストの途中でなくなっていたため、`target/test-todo.db` というファイルを使うよう変更。
4. **見た目**：タイトル横の `*` の改行、狭い画面で表が潰れる、再読み込み時の表のちらつき、の 3 点を修正。

**環境についての注意**

- この Mac の `/usr/local/bin/wget` は古い Intel 用で動かず、`./mvnw` が失敗する。
- JDK 21 は Homebrew の仕様で PATH に自動では入らないため、`JAVA_HOME` の設定が必要。

---

## 3. wget の入れ直し

### 質問

はい、入れ直す

### 作業内容

- 古い wget は Intel 版 Homebrew（`/usr/local`）が入れたものだった。その Homebrew 自体がこの Mac では動かないため、`brew uninstall` と同じ削除（`/usr/local/bin/wget` のリンクと `/usr/local/Cellar/wget`）を手作業で行った。
- `brew install wget` で arm64 版 GNU Wget 1.25.0 を `/opt/homebrew/bin/wget` に入れた。
- 保存済みの Maven を一度消し、`./mvnw` が wget で取得し直せることと、`./mvnw test` が通ることを確認した。

### 回答

wget を入れ直し、`./mvnw` が普通の PATH のまま動くようになりました。PATH から `/usr/local/bin` を外す回避策は `.claude/launch.json` と README から削除しました。

`/usr/local` には古い Intel 版 Homebrew がまだ残っています。そこから入れたほかのコマンドも、同じように「Bad CPU type」で動かない可能性があります。

---

## 4. SQLite データベースファイルの場所

### 質問

sqlite データベースファイルは どこにありますか？

### 回答

アプリのデータベースは **`backend/todo.db`** です。場所は `application.properties` の次の行で決まっています。

```
spring.datasource.url=jdbc:sqlite:todo.db
```

この `todo.db` は相対パスなので、**バックエンドを起動したフォルダ**に作られます。`backend/` で `./mvnw spring-boot:run` を実行すれば `backend/todo.db` になります。別のフォルダから起動すると、そこに新しい空の `todo.db` ができるので注意してください。場所を固定したい場合は `jdbc:sqlite:/絶対パス/todo.db` のように書き換えます。

テストではこれとは別に `backend/target/test-todo.db` を使います。テストのたびに作り直されるので、アプリのデータには影響しません。

中身は次のように確認できます（macOS には `sqlite3` が最初から入っています）。

```
sqlite3 backend/todo.db "SELECT * FROM todos;"
```

---

## 5. frontend の主要な設定ファイル

### 質問

frontend ディレクトリ配下の構成ファイルの中で 主要なものを解説してください

### 回答

#### package.json：依存ライブラリとコマンドの定義

| コマンド | 実行内容 | 用途 |
|---|---|---|
| `npm start` | `ng serve` | 開発サーバー起動（:4200） |
| `npm run build` | `ng build` | 本番用ビルド（`dist/` に出力） |
| `npm run watch` | `ng build --watch` | 保存するたびに再ビルド |
| `npm test` | `ng test` | テスト実行 |

- **dependencies（実行時に使う）**：`@angular/core` などの Angular 本体。`@angular/forms` は登録フォームで使用。`rxjs` は HTTP 通信の結果を受け取る `Observable` を提供。`@angular/router` は雛形に入っているが今回は未使用。
- **devDependencies（開発時だけ使う）**：`@angular/cli` と `@angular/build`（`ng` コマンドとビルドツール）、`typescript`、`vitest`、`jsdom`。
- `^21.2.0` は「21.x.x の範囲で最新を使う」という意味。実際に入ったバージョンは `package-lock.json` に記録される。

#### angular.json：Angular CLI の設定

- **build**：`browser: "src/main.ts"` がアプリの起点。`assets` で `public/` をコピー、`styles` で全体の CSS を指定。
  - `production`：`budgets` でファイルサイズの上限を設定（初期読み込み 500kB で警告、1MB でエラー。コンポーネントの CSS は 4kB で警告）。`outputHashing` でファイル名にハッシュを付けてキャッシュ問題を防ぐ。
  - `development`：最適化をせず、デバッグ用のソースマップを出力。
- **serve**：標準は `development` 設定で起動。今回 `proxyConfig: "proxy.conf.json"` を追加。
- **test**：Vitest でテストを実行。

#### proxy.conf.json：API の転送設定（今回追加）

```
{ "/api": { "target": "http://localhost:8080", "secure": false } }
```

開発サーバー（:4200）が受けた `/api/...` へのリクエストを Spring Boot（:8080）へ転送します。このため `todo.service.ts` では URL を `/api/todos` と相対パスで書け、CORS の制限にもかかりません。`ng serve` のときだけ働くので、本番環境では Nginx などで同じ転送を設定します。

#### TypeScript の設定（3 つのファイル）

| ファイル | 役割 |
|---|---|
| `tsconfig.json` | 共通の設定（下の 2 つが引き継ぐ） |
| `tsconfig.app.json` | アプリ用。`*.spec.ts` 以外が対象 |
| `tsconfig.spec.json` | テスト用。Vitest の `describe` や `it` を型として認識させる |

- `strict: true`：厳しい型チェック。`null` や `undefined` の扱いも厳密になる。
- `target: "ES2022"`：出力する JavaScript のバージョン。
- `strictTemplates: true`：HTML テンプレートの中も型チェックし、`todo.titel` のような書き間違いをビルド時にエラーにする。

#### アプリの起動に関わるファイル（src/）

| ファイル | 役割 |
|---|---|
| `src/index.html` | 最初に読み込まれる HTML。`<app-root>` の位置にアプリが表示される |
| `src/main.ts` | アプリの起点。`bootstrapApplication(App, appConfig)` で起動 |
| `src/app/app.config.ts` | 全体で使う機能の登録。`provideHttpClient(withFetch())` を追加 |
| `src/styles.css` | 全体に効く CSS |

#### その他

- `package-lock.json`：実際に入ったライブラリの正確なバージョン。Git にコミットする。
- `.gitignore`：`node_modules/` や `dist/` など Git に含めないもの。
- `.editorconfig` / `.prettierrc`：コードの書式設定。
- `.vscode/`：VS Code のおすすめ拡張機能やデバッグ設定。
- `.angular/cache/`：ビルドのキャッシュ（消しても問題なし）。

**処理の流れ**

```
index.html → main.ts → app.config.ts（HttpClient を登録）→ App コンポーネント
                                                        ↓ /api/todos
                                  ng serve → proxy.conf.json → Spring Boot :8080
```

---

## 6. frontend/src/app/ のファイル

### 質問

frontend/src/app/ の下にある ファイルについて 解説してください

### 回答

```
src/app/
├── app.config.ts      アプリ全体で使う機能の登録
├── app.ts             画面のロジック（データの持ち方と操作）
├── app.html           画面の HTML テンプレート
├── app.css            この画面だけに効く CSS
├── app.spec.ts        画面のテスト
└── todo/
    ├── todo.model.ts    データの型
    └── todo.service.ts  API 呼び出し
```

**役割分担**

```
app.html  ──(ボタン操作)──▶  app.ts  ──▶  todo.service.ts  ──HTTP──▶  Spring Boot
   ▲                          │                 │
   └──(画面を更新)── signal ◀─┘        todo.model.ts（型）
```

#### todo/todo.model.ts：データの型

- **`Todo`**：サーバーから返ってくる TODO 1 件の形。Java の `Todo` エンティティを JSON にしたものと同じ形。
- **`TodoRequest`**：登録・更新のときに送る形。`id` と日時はサーバー側で決めるので含めない。
- `description: string | null`：説明は空でもよいので `null` を許可。
- `createdAt` は JSON では文字列で届くため `string` 型。表示時に `date` パイプで整形する。

#### todo/todo.service.ts：API 呼び出し

| メソッド | HTTP |
|---|---|
| `list()` | GET /api/todos |
| `get(id)` | GET /api/todos/{id} |
| `create(req)` | POST /api/todos |
| `update(id, req)` | PUT /api/todos/{id} |
| `delete(id)` | DELETE /api/todos/{id} |

- `@Injectable({ providedIn: 'root' })`：アプリ全体で 1 つだけ作られ、どこからでも `inject(TodoService)` で取り出せる。
- 戻り値は `Observable`。`subscribe()` を呼んだときに初めて通信が始まる。
- `http.get<Todo[]>(...)` の型指定は、実行時に中身を検査するわけではない。
- 通信の処理をサービスに分けるのは、ほかの画面から使えるようにするためと、テストで差し替えやすくするため。

#### app.config.ts：アプリ全体の設定

- `provideHttpClient(withFetch())`：`HttpClient` を使えるように登録する。`withFetch()` でブラウザ標準の `fetch` を使う。登録しないと `TodoService` が `HttpClient` を受け取れずエラーになる。
- `provideBrowserGlobalErrorListeners()`：どこにも捕まえられなかったエラーをまとめて受け取る（雛形の設定）。

#### app.ts：画面のロジック

- **コンポーネントの宣言**：`imports: [ReactiveFormsModule, DatePipe]` のように、使う機能をコンポーネント自身に書くスタンドアロン形式。NgModule は使わない。
- **状態は signal で持つ**：`todos`（一覧）、`editingId`（null なら新規登録、数値なら編集中）、`errorMessage`、`loading`。値が変わると画面が自動で更新される。zone.js を使わない設定なので signal が必要。
- **フォーム**：`fb.nonNullable.group({...})` で入力欄ごとに初期値とチェックを定義。チェック内容はサーバー側の `@NotBlank` / `@Size` と同じ。`nonNullable` で `reset()` 時に初期値へ戻る。

| メソッド | 操作 | 内容 |
|---|---|---|
| `ngOnInit()` → `load()` | 一覧取得 | 表示時に一覧を読み込む |
| `save()` | 登録 / 更新 | 入力に誤りがあればエラー表示して中断。`editingId` で create と update を切り替え |
| `startEdit(todo)` | — | 内容をフォームに入れて編集モードにする |
| `cancelEdit()` | — | 新規登録モードに戻す |
| `toggleCompleted(todo)` | 更新 | `completed` だけ反転して PUT |
| `remove(todo)` | 削除 | `confirm()` で確認して DELETE |

- 操作のたびに `load()` で一覧全体を読み直すのは、分かりやすさを優先した作り。本格的なアプリでは signal の中身だけを書き換えるほうが効率的。
- **エラー処理**：`status === 0` なら「バックエンドに接続できません」、`err.error.errors` があればサーバーのメッセージを表示、それ以外は「エラーが発生しました (番号)」。

#### app.html：画面のテンプレート

- `@if (errorMessage(); as msg)`：エラーがあるときだけ表示。
- `[formGroup]` と `formControlName` でフォームと入力欄をつなぐ。`touched` の欄だけエラーを表示する。
- `@for (todo of todos(); track todo.id)`：ID が同じ行は作り直さずに使い回す。`@empty` で空のときの表示。
- `[class.done]` で完了した行に打ち消し線、`[class.editing]` で編集中の行を黄色に。
- `| date: 'yyyy/MM/dd HH:mm'` で日時を整形。
- `@if (loading() && todos().length === 0)`：データが 1 件もないときだけ「読み込み中」を出し、表のちらつきを防ぐ。

#### app.css：この画面だけに効く CSS

- Angular が自動でこのコンポーネントの中だけに効くように調整する。
- `tr.done .title` で打ち消し線、`tr.editing` で編集中の背景色。
- `.table-wrap { overflow-x: auto }` で、狭い画面では表を横スクロールさせる。

#### app.spec.ts：画面のテスト

- `provideHttpClientTesting()` で実際には通信せず、リクエストを途中で受け止める。
- `expectOne('/api/todos')` で一覧取得が 1 回送られたことを確認し、`flush()` で用意したデータを返す。
- そのデータが表に表示されることを確認。`httpMock.verify()` で想定外のリクエストがないことも確認する。

---

## 7. backend の主要なファイル

### 質問

backend 配下の主要なファイルについて解説してください

### 回答

```
backend/
├── pom.xml                          依存ライブラリとビルドの設定
├── mvnw / mvnw.cmd / .mvn/          Maven Wrapper
├── todo.db                          SQLite のデータベース（起動時に自動で作成）
└── src/
    ├── main/
    │   ├── resources/application.properties   アプリの設定
    │   └── java/com/example/backend/
    │       ├── BackendApplication.java        起動クラス
    │       ├── config/
    │       │   ├── WebConfig.java              CORS の設定
    │       │   └── GlobalExceptionHandler.java エラー応答の形式
    │       └── todo/
    │           ├── Todo.java                   エンティティ
    │           ├── TodoRequest.java            受け取る入力値
    │           ├── TodoRepository.java         DB へのアクセス
    │           ├── TodoService.java            処理の本体
    │           ├── TodoController.java         REST API の窓口
    │           └── TodoNotFoundException.java  データがないときの例外
    └── test/
        ├── resources/application.properties   テスト用の設定
        └── java/.../BackendApplicationTests.java, todo/TodoControllerTests.java
```

**リクエストの流れ**

```
HTTP ─▶ TodoController ─▶ TodoService ─▶ TodoRepository ─▶ Hibernate ─▶ SQLite (todo.db)
          (入力チェック)    (トランザクション)  (Spring Data JPA)
            │
            └─ エラー時 ─▶ GlobalExceptionHandler / TodoNotFoundException
```

パッケージは層ごとではなく機能ごと（`todo/`）に分けています。

#### pom.xml：依存ライブラリとビルドの設定

`spring-boot-starter-parent` 4.2.0 を親にすることで、Spring Boot が動作確認済みのバージョン一式を管理します。

| 依存ライブラリ | 役割 |
|---|---|
| `spring-boot-starter-webmvc` | REST API と組み込み Tomcat。JSON 変換は Jackson 3 |
| `spring-boot-starter-data-jpa` | JPA / Hibernate と Spring Data |
| `spring-boot-starter-validation` | `@NotBlank` などの入力チェック |
| `org.xerial:sqlite-jdbc` | SQLite の JDBC ドライバ（追加） |
| `hibernate-community-dialects` | Hibernate を SQLite に対応させる部品（追加） |
| `*-test` 系 | テスト用（JUnit、MockMvc など） |

#### application.properties：アプリの設定

- `spring.datasource.url=jdbc:sqlite:todo.db`：起動したフォルダの `todo.db` を使う。
- `hikari.maximum-pool-size=1`：SQLite はファイル全体をロックするため、同時書き込みによる `database is locked` を防ぐ。
- `ddl-auto=update`：エンティティに合わせてテーブルを自動で作る・列を追加する。列の削除や型の変更には対応しないので、本番では Flyway などを使うのが一般的。
- `show-sql=true`：実行した SQL をログに出す。
- `open-in-view=false`：データベースとのやり取りを Service の中だけに限定する。

#### Java クラス

- **BackendApplication.java**：`@SpringBootApplication` で、同じパッケージ以下のクラスを自動で読み込む起動クラス。
- **Todo.java**：`todos` テーブルの 1 行に対応するエンティティ。ID は DB の自動採番（`IDENTITY`）。`@PrePersist` / `@PreUpdate` で日時を自動設定し、`createdAt` は `updatable = false`。id と日時には setter を用意していない。
- **TodoRequest.java**：入力値の record。`@NotBlank` / `@Size` で日本語のエラーメッセージを指定。`completed` を `Boolean` にしているのは、省略時に Jackson 3 の変換が失敗するのを防ぐため。エンティティと分けるのは、`id` や日時をクライアントに指定させないため。
- **TodoRepository.java**：`JpaRepository<Todo, Long>` を継承するだけで、`findAll` / `findById` / `save` / `deleteById` などが使える。
- **TodoService.java**：`@Transactional` で、途中で例外が起きたら変更を取り消す。読み取りは `readOnly = true`。依存オブジェクトはコンストラクタで受け取る。`create` と `update` の共通処理を `apply()` にまとめている。
- **TodoController.java**：`@RestController` で戻り値を JSON にして返す。`@Valid @RequestBody` で入力チェック、`@PathVariable` で URL の ID を受け取る。登録は 201、削除は 204 を返す。
- **TodoNotFoundException.java**：`@ResponseStatus(NOT_FOUND)` 付きの例外。投げるだけで 404 になる。
- **WebConfig.java**：`localhost:4200` からの CORS を許可。開発中はプロキシ経由なので実際には使われず、フロントエンドから直接 :8080 を呼ぶ構成のための設定。
- **GlobalExceptionHandler.java**：`@RestControllerAdvice` で、入力チェックの失敗を `{"errors": [...]}` という形で返す。フロントエンドはこの形を前提にしている。

#### テスト

- **テスト用 application.properties**：`target/test-todo.db` を使い、`ddl-auto=create` で毎回作り直す。
- **BackendApplicationTests**：アプリが起動できるかを確認（雛形のまま）。
- **TodoControllerTests**：`crudFlow` で登録（201）→ 取得 → 更新 → 削除（204）→ 取得（404）の流れを確認。`validationError` で空のタイトルに 400 とエラーメッセージが返ることを確認。

#### Maven Wrapper（mvnw）

`./mvnw` を実行すると、指定された Maven 3.10.2 を自動でダウンロードして使います。Maven を別にインストールしなくても、全員が同じバージョンでビルドできます。

| コマンド | 内容 |
|---|---|
| `./mvnw spring-boot:run` | 起動 |
| `./mvnw test` | テスト |
| `./mvnw package` | 実行可能 jar を作成（`java -jar` で起動） |

---

## 8. Angular とデータベースの間に Spring Boot を挟むメリット・デメリット

### 質問

Angular と データベースの間に SpringBoot を挟む メリット、デメリットをおしえて

### 回答

Angular はユーザーのブラウザで動くので、サーバー上の SQLite ファイルを直接開くことはできません。実際の選択肢は次の 2 つです。

- **A. 自分でバックエンドを書く**（今回の Spring Boot。Node.js や Go なども同じ）
- **B. ブラウザから直接使えるデータベースサービスを使う**（Firebase、Supabase など）

#### メリット

1. **セキュリティを確保しやすい**：データベースの接続先やパスワードがブラウザに渡らない。入力チェックをサーバー側で必ず行える。権限の判断をサーバーに集約できる。
2. **処理の本体を 1 か所にまとめられる**：スマホアプリなど別のクライアントが増えても、同じ API で処理がそろう。
3. **データベースを画面から切り離せる**：SQLite を PostgreSQL に変えても、API の形を保てばフロントエンドは修正不要。
4. **複数の更新をまとめて扱える**：`@Transactional` で「全部成功か全部取り消し」を保証できる。
5. **ほかのシステムとつなぎやすい**：メール送信、外部 API、定期処理などを追加しやすく、API キーもブラウザに渡らない。
6. **Java のライブラリや知識を活かせる**：Spring Security、Spring Batch など。

#### デメリット

1. **作るものと動かすものが増える**：クラス、設定、JDK、Maven が必要で、運用も 2 つになる。
2. **同じことを 2 回書く必要がある**：型と入力チェックがフロントエンドとバックエンドの 2 か所にあり、食い違いやすい。
3. **通信が 1 段増える**：わずかに遅くなる（たいていは問題にならない程度）。
4. **開発環境の準備が大変になる**：今回も JDK、wget、`JAVA_HOME`、CORS とプロキシの設定が必要だった。
5. **サーバーの費用と管理が必要**：Java は起動に数秒かかり、待機中もメモリを数百 MB 使う。
6. **リアルタイムの更新は自分で作る必要がある**：WebSocket などの実装が必要。

#### どちらを選ぶか

| 状況 | おすすめ |
|---|---|
| 業務システム、決済や在庫などの重要な処理、他システム連携 | Spring Boot を挟む |
| 認証・権限・監査ログが厳しく求められる | Spring Boot を挟む |
| 将来スマホアプリなど複数のクライアントから使う | Spring Boot を挟む |
| 個人開発や試作、少人数ですぐ公開したい | Firebase や Supabase |
| データの読み書きが中心で、複雑な処理がほとんどない | データベースサービスか Node.js |
| チームに Java の経験がない | Node.js（NestJS など） |

**まとめ**：Spring Boot を挟むと、作るもの・動かすものが増える代わりに、セキュリティ、処理の一元化、変更への強さが手に入ります。今回の TODO アプリならデータベースサービスでも十分ですが、このサンプルは業務アプリの基本的な構成を学ぶためのものなので、Spring Boot を挟む形が適しています。
