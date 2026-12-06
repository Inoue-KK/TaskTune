# todo-list

## Claude へのルール

- **コミット前に必ず CLAUDE.md を更新すること。** 機能追加・変更・UI改修を行った場合、対応する記述をコードと同じコミットに含める。
- コミットメッセージは英語・Conventional Commits 形式・1行のみ（本文・箇条書き不可）
- コミット粒度は機能単位で細かく。複数の独立した変更は別コミットにする
- 実機動作確認の返答があるまでコミットしない
- コミット時は Git 管理外の pre-commit hook（`.git/hooks/pre-commit`）が、本物の識別子（Bundle ID・App Group ID・Team ID）がコミット対象に含まれていないかを検査する。`--no-verify` などで hook を迂回しないこと

シンプルでモダンなデザインのiOS向けTodoリストアプリ。アプリ名は **TaskTune**。

## 技術スタック

- **言語:** Swift
- **UI:** SwiftUI
- **データ永続化:** SwiftData
- **対象プラットフォーム:** iOS 26.0+
- **最小構成:** Xcodeデフォルトテンプレートをベースに構築

## ファイル構成

```
todo-list/
├── todo_listApp.swift        # エントリポイント（App Group対応・WidgetKit連携）
├── TodoList.swift            # リストモデル（@Model）
├── Todo.swift                # Todoモデル（@Model、TodoListと親子関係）
├── WidgetTheme.swift         # ウィジェットテーマモデル（両ターゲット共通）
├── ListsView.swift           # ホーム画面（リスト一覧・ディープリンク対応）
├── ContentView.swift         # リスト詳細画面（Todo一覧・セクション分け）
├── SettingsView.swift        # 設定画面（Form・push遷移）
├── HelpView.swift            # ヘルプ画面（Settingsからpush遷移。通知トラブルシューティング用）
├── AddListView.swift         # リスト追加シート
├── AddTodoView.swift         # Todo追加シート（期日・繰り返し設定トグル付き）
├── EditTodoView.swift        # Todo編集シート（タイトル・期日・繰り返し変更）
├── NotificationManager.swift # UserNotifications管理（スケジュール・キャンセル・権限）
├── WeekdaySelectorView.swift # 曜日選択UI（Weekly繰り返し時に表示）
├── NumberStepperField.swift  # +/-ボタン付き数値入力（タップでキーボード直接入力も可能）
├── RenameListView.swift      # リスト名変更シート
├── ListReminderView.swift    # リストリマインダー設定シート
├── WidgetThemeListView.swift # ウィジェットテーマ一覧（Settingsからpush遷移）
├── WidgetThemeEditView.swift # ウィジェットテーマ編集（ColorPicker・プレビュー）
├── WidgetPreviewViews.swift  # ウィジェットプレビュー用ビュー（WidgetKit非依存）
├── Info.plist                # URLスキーム（tasktune）登録・暗号化申告
├── PrivacyInfo.xcprivacy     # プライバシーマニフェスト（UserDefaults API の使用理由。CA92.1=@AppStorage のアプリ単体の設定、1C8F.1=App Group 経由でウィジェットと共有するテーマ）
├── todo-list.entitlements    # App Group
├── Assets.xcassets/          # アプリアイコン（Light/Dark/Tinted）・AccentColor
├── en.lproj/
│   └── Localizable.strings   # 英語ローカライズ文字列
└── ja.lproj/
    └── Localizable.strings   # 日本語ローカライズ文字列

TodoListWidget/
├── TodoListWidgetBundle.swift  # ウィジェットのエントリポイント（@main）
├── TodoListWidget.swift        # ウィジェット実装（Small/Medium/Large・インタラクティブ対応。iOS 27以上はExtra-Largeも対応）
├── Info.plist                  # WidgetKit Extension 設定
├── PrivacyInfo.xcprivacy       # プライバシーマニフェスト（UserDefaults API の使用理由。App Group の UserDefaults のみ使うため 1C8F.1）
├── Assets.xcassets/            # ウィジェット用 AccentColor・WidgetBackground
├── en.lproj/
│   └── Localizable.strings   # ウィジェット Extension 用英語ローカライズ
└── ja.lproj/
    └── Localizable.strings   # ウィジェット Extension 用日本語ローカライズ

TodoListWidgetExtension.entitlements  # ウィジェット Extension の App Group（リポジトリ直下に配置）

icon-design/              # アイコン制作用素材（Xcodeビルド対象外）
└── TaskTune.icon/        # Icon Composer のアイコンソース。アプリが使うのは書き出し済みの Assets.xcassets 内 PNG
```

## 主な機能

- 複数のTodoリストを作成・管理（タイトル付き）
- リスト名の変更（一覧画面のスワイプ or 詳細画面のタイトルタップ）
- 検索（ホーム画面の `.searchable` バー）：リスト名と全Todoのタイトルを横断検索。結果は「Lists」「Todos」セクションに分けて表示し、Todo結果には親リスト名を併記。Todo結果タップで該当リストへ遷移（検索文字列はクリア）。完了済みTodoも検索対象に含む。検索中は + ボタンを非表示
- Todoの追加（シートUI）。「Notify on due date」トグルで期日（日時）と通知を同時に設定。期日設定時に「Repeat」トグルで繰り返しをON/OFFし、ONの場合に間隔（Daily/Weekly/Monthly/Yearly）を選択可能。Daily/Monthly/Yearly は N 日/月/年ごとの Stepper で間隔指定可能。Weekly 選択時は曜日ボタン（WeekdaySelectorView）で複数曜日を指定可能。繰り返し設定時は「End Repeat」ピッカーで終了条件（Never / After N repeats / On Date）を選択可能。期日設定時に「完了済みの場合は通知されません。」の注釈を表示
- Todo行タップで編集シートを表示（タイトル・期日・繰り返しを変更可能）
- タップでチェックON/OFF（アニメーション付き）。完了時にサウンド・ハプティクスを発火（設定でON/OFF可能）。完了/未完了切替時は `NotificationManager.schedule(for:)` を呼び出し、繰り返しTodoは現サイクル分だけ抑止して未来サイクルの先読み通知は維持される
- 期日（dueDate）の表示：未完了Todoの行に期日ラベルを表示（期限切れ=赤、当日=オレンジ、将来=グレー）
- 繰り返しTodoの表示：行に🔁アイコンを表示。未達成回数が1以上の場合は「Missed ×N」ラベルを赤で表示
- 期日通知：UserNotifications（ローカル通知）。期日到達時にバナー通知。通知から「Mark Complete」アクションで直接完了可能。バナータップで該当リストへ遷移。アプリ起動時に通知権限を要求
- 繰り返しTodoの通知先読み：`NotificationManager.maxScheduledOccurrences`（デフォルト7）件分の未来サイクル通知を一度に登録。アプリを長期間開かなくても N サイクル分は通知が継続発火する。アプリを `.active` 復帰した際に未来サイクル分を補充（top-up）する
- 繰り返しTodoの自動前進：アプリがフォアグラウンドに戻ったとき（scenePhase == .active）に期日超過した繰り返しTodoをスキャン。未完了は missedCount を加算して次周期へ前進、完了済みはリセットして次周期へ前進（Pending に戻す）
- リストリマインダー：各リストに未達成件数を通知するリマインダーを設定可能（`ListReminderView`）。「Notify incomplete tasks」トグルでON/OFF。繰り返し間隔（Daily/Weekly/Monthly/Yearly）・N単位ごと指定・曜日選択（Weekly時）・「End Repeat」ピッカーで終了条件（Never/After N/On Date）を提供。未達成件数がゼロの場合は通知しない。ContentView ツールバーのベルアイコンから設定（有効時は `bell.fill`+アクセントカラー）。Todo完了・削除時およびフォアグラウンド復帰時に自動再スケジュール。単発（繰り返しなし）のリマインダーは発火後に設定値を残す意味がないため、フォアグラウンド復帰時に `reminderTime` が過去日時になっていれば自動で `reminderEnabled` をOFF・`reminderTime` をクリアする（ベルの色や設定画面に発火済みの古い値が残り続けるのを防ぐ）
- 「未完了」「完了」セクションへの自動振り分け
- スワイプで削除（リスト・Todo両対応）。リスト削除時は確認ダイアログを表示（全Todoが cascade delete されるため）。リスト削除時は cascade delete される各Todoの通知とリストリマインダー通知も明示的にキャンセルする（cascade delete 自体はキャンセル処理を伴わないため）
- ドラッグで並び替え（リスト一覧・Pending/Completedセクション内のTodo）
- エンプティステート表示
- ホーム画面ウィジェット（Small/Medium/Large。iOS 27以上はExtra-Large〈縦長、`.systemExtraLargePortrait`〉も対応）
  - Extra-Largeは専用ビューを作らず、`LargeWidgetView` をそのまま流用（`GeometryReader` で利用可能な高さから表示件数を動的計算する既存の仕組みがそのまま使えるため）。`supportedFamilies` への追加・エントリビューの分岐はいずれも `if #available(iOS 27.0, *)` でガード
  - Large/Extra-LargeのPending/Completed表示件数は、Pendingを優先して実際に必要な行数だけ確保し、余った高さをCompletedに回す方式（`normalTodoList(availableHeight:)`）。Pendingの件数が少ない時はCompletedがその分多く表示される。以前は固定6:4比率で分割しており、Pendingが少ないと下半分が空白のまま残るバグがあった（2026-11-22修正）。同じロジックが `WidgetPreviewViews.swift` の `LargeWidgetPreview`・`ExtraLargeWidgetPreview` にも重複しているため、修正時は3箇所とも揃えること
  - 「Show Completed」トグルはLargeとExtra-Largeで共通の効果を持つため、補足文言（Large only / Large・Extra Large only）もiOS 27以上かどうかで自動的に切り替わる
  - 表示するリストをウィジェット設定で選択可能。選んだリストは名前ではなく `TodoList.externalID`（`TodoListEntity` / `TodoListEntityQuery`）で保存するため、リスト名を変更しても同じリストを表示し続ける。選んだリストが見つからない場合（削除済みなど）は、別のリストを代わりに表示せず「リストが見つかりません／ウィジェットを編集してリストを選び直してください」の案内を表示する（以前は先頭のリストにフォールバックしており、リスト名を変更するとウィジェットが勝手に別のリストに切り替わる不具合があった。2026-11-28修正）。iOS は描画のたびに保存済みの ID を `TodoListEntityQuery.entities(for:)` で問い合わせ、該当なしだと設定を空にしてウィジェットに渡す（保存済みの設定自体は残るため、編集画面には削除前のリスト名が表示されたまま）。そのままだと初期設定の案内が出て編集画面と食い違うため、存在しない ID には仮の項目（「削除されたリスト」）を返して `list` を空にしないようにしている。仮の項目は `suggestedEntities()` には含めないため、選択肢には出てこない（2026-12-06、シミュレータで確認）
  - 旧バージョンで設定済みのウィジェットはリスト名（`SelectListIntent.listTitle`）しか保存していないため、`list` が未設定の場合のみ、アップデート時点のリスト名（`TodoList.legacyTitle`）で照合する。現在のリスト名では照合しないため、アップデート後にリスト名を変更しても同じリストを表示し続け、ユーザーにリストを選び直してもらう必要はない。`listTitle` は互換用で、`parameterSummary` に含めないことで設定画面には表示しない。**`listTitle` の `optionsProvider: ListNamesProvider()` は旧バージョンと同じ定義のまま残すこと**。外すと保存済みの値が読み込まれず nil になり、旧設定のウィジェットに初期設定の案内が表示されてしまう（2026-12-06、1.1→新版へのアップデートをシミュレータで再現して判明。アップデート直後のウィジェットは1.1が描画した画像が残っているため、再描画されるまで問題に気づけない）。iOSの仕様上、アプリ側から既存ウィジェットの設定を書き換えることはできない
  - ウィジェット設定でテーマを選択（アプリ内で作成したテーマを適用）
  - ウィジェット設定で操作モードを選択（「タップで完了」／「読み取り専用」）。全サイズ共通
  - 「タップで完了」モード時はチェックボックスをタップしてTodoを完了にできる（iOS 17 Interactive Widgets）
  - Todo完了タップはチェックボックス領域のみ受け付ける（誤タップ防止）
  - 完了ボタン（`CompleteTodoIntent`）は対象Todoを `Todo.notificationID`（`todoID` パラメータ）で照合する。以前はリスト名＋Todo名で照合しており、同名Todoがあると別のTodoが完了になる恐れがあった。旧バージョンのウィジェットが描画したボタン（`todoID` が nil）のみ、アップデート時点のリスト名（`legacyTitle`）＋Todo名で照合する。`TodoWidgetEntry` は表示用のタイトル配列と同じ並びで `pendingTodoIDs`・`completedTodoIDs` を持つ（2026-11-28修正）
  - Todo完了時にチェックマークのフラッシュアニメーションを表示してからデータ更新。フラッシュ表示は0.5秒（`TodoWidgetProvider.timeline(for:in:)` の `addingTimeInterval`）
  - Smallウィジェットはヘッダー＋Todoリスト表示（Medium/Largeと同様のレイアウト、横パディング12pt）
  - 未設定時（`list`・`listTitle` がともに nil）は先頭リストにフォールバックせず、操作案内テキストを表示（`isSetup: true`）。Smallは `.caption` フォント＋折り返し、Medium/Largeは通常フォントで表示
  - ウィジェットタップで該当リストを直接開く（ディープリンク）
  - アプリがバックグラウンドに移行したタイミングでウィジェットを自動更新
  - iOS 26 Liquid Glass（Accented rendering mode）対応
  - ウィジェット設定に `.contentMarginsDisabled()` を適用し、システム自動マージンを無効化。プレビューとの表示一致を保証
  - Smallのヘッダー件数表示はコンパクト形式（チェックボックスアイコン＋数字）。Medium/Largeは `%lld left` / `%lld done` のテキスト形式。`WidgetHeaderView` が `@Environment(\.widgetFamily)` で分岐
- 設定画面（ListsView右上のギアアイコン → push遷移）
  - Appearance セクション：アクセントカラーを `UIColorPickerButton`（ポップオーバーピッカー）で設定。`@AppStorage("accentColor")` に hex 文字列（例: `#007AFF`）で保存
  - Sound・Haptic Feedbackのトグル（`@AppStorage` で永続化）
  - Sound有効時にSound Effect選択画面へのNavigationLink表示（タップでプレビュー再生）
  - About（バージョン情報）
  - Help（Aboutの下）：`HelpView`へのpush遷移。未知の不具合で通知がズレた場合の保険機能「通知のリフレッシュ」ボタンを配置。症状説明・ボタン・「改善しない場合は開発者まで報告してください」の案内文で構成し、設定一覧に直接置かず一段ワンクッションを置くことで、通常は使わない機能であることを示す。ボタン押下→確認アラート→実行→完了アラートの流れ。保留中の全通知を消去し、現在のTodo・リストリマインダー設定から再登録する（データ自体は変更しない）。通知権限がOFFの場合は実行前に検知し「Notifications Disabled」アラート（Open Settings誘導）を表示。iOSのアプリごと通知登録上限（64件）超過等により意図した件数より少なく登録された可能性がある場合は、完了アラートにその旨の注意文を追加表示
- ウィジェットテーマ管理（設定画面 → Widget Themes）
  - アプリ内でテーマを作成・編集・削除
  - Small/Medium/Large（+ iOS 27以上はExtra-Large）のリアルタイムプレビュー付き。サイズ切り替えピッカーは横スクロール可能（画面幅やサイズ種類数に関わらずボタンサイズを一定に保つため）
  - アクセントカラー・背景色・テキスト色をColorPickerで自由に設定
  - 文字サイズ・行の高さ・チェックボックス位置・表示設定も編集可能
  - チェックボックスのデザインを10種類から選択可能（`WidgetCheckboxStyleValue`）
  - 複数テーマを保存し、ウィジェットごとに使い分け可能

## 設計方針

- SwiftDataで永続化。`TodoList` が `@Relationship(deleteRule: .cascade)` で `Todo` を管理
- リスト削除時にTodoも自動削除される
- `TodoList.sortOrder` と `Todo.sortOrder` で並び順を永続管理（ドラッグ並び替え時に更新）
- システムカラーを使用してダーク/ライトモードに自動対応
- ローカライズは英語（en）・日本語（ja）に対応済み。`Text("literal")` は `LocalizedStringKey` として自動ローカライズ。変数文字列は `Text(LocalizedStringKey(variable))` または `NSLocalizedString` を使用
- iCloud同期（CloudKit連携）は未実装。Apple Developer Programには加入済みのため技術的な障害はないが、対応するかどうかは別途設計相談の上で判断する
- 不要な抽象化を避け、最小限のコードで実装する
- App Group（`group.com.yourname.tasktune`）経由でメインアプリとウィジェットがSwiftDataストアを共有
- ウィジェットとのディープリンクはURLスキーム `tasktune://list/{TodoList.externalID}` を使用。以前はリスト名を載せており、「/」「%」を含むリスト名だとウィジェットから該当リストを開けなかった（2026-11-28修正）。アプリ側（`ListsView.onOpenURL`）は `URLComponents.percentEncodedPath` から値を取り出して1回だけデコードし（`pathComponents` は「/」で分割済み・デコード済みのため使わない）、externalID で照合、見つからなければ旧バージョンのウィジェットが作ったURLとみなしてアップデート時点のリスト名（`legacyTitle`）で照合する
- `ListsView` は `NavigationPath` でプログラマティックナビゲーションに対応。`.toolbarTitleDisplayMode(.inline)` でタイトルを常に中央固定
- 設定画面（`SettingsView`）は `ListsView` の `NavigationStack` 内に push 遷移。独自の `NavigationStack` を持たない
- `WidgetThemeListView` は `SettingsView` からの push 遷移先。独自の `NavigationStack` を持たない
- サウンドは `AVAudioEngine` + `AVAudioPlayerNode` で波形を生成して再生（`AVAudioSession` カテゴリ `.ambient` でメディアボリューム連動）。ハプティクスは `.sensoryFeedback(.success)` を使用。どちらも Todo 完了時のみ発火
- サウンドの種類は `CompletionSound` enum（`SettingsView.swift`）で管理。設定画面の「Sound Effect」から選択・プレビュー可能
- 設定値は `@AppStorage`（`soundEnabled`・`hapticEnabled`・`selectedSound`・`accentColor`）で永続化
- アクセントカラー（`accentColor`）は hex 文字列で保存。`Color(hex:)` / `.hexString` / `.isLight` 拡張（`SettingsView.swift`）で変換・明度判定。適用箇所：+ ボタン（`.glassEffect` tint・アイコン色）・Todoチェックマーク（`.symbolRenderingMode(.palette)` で丸とチェックを独立指定）・各種トグルスイッチ（Sound / Haptic / Due Date / List Reminder の Notify・Repeat）・Add/Save/Add List ボタン背景・WeekdaySelectorView の選択曜日。歯車アイコンはシステムデフォルト色（淡い色を選んだ際の視認性確保のため）。テキストへのグローバル tint は使わない
- アクセントカラーが明色（`isLight == true`）の場合、前景色は `Color(white: 0.3)`（濃いグレー）を使用。暗色の場合は `Color.white`。`isLight` は BT.601 輝度式（`0.299R + 0.587G + 0.114B > 0.6`）で判定。ダークモードに左右されない固定色を使うことで一貫したコントラストを確保
- `UIColorPickerButton`（`WidgetThemeEditView.swift`）はウィジェットテーマ編集と `SettingsView` の両方から使用するため `internal`（非 `private`）
- `WidgetThemeEditView` の Display セクションのトグルは `.tint(theme.accentColor)` で編集中テーマのアクセントカラーを反映
- `WidgetThemeEditView` の縦向きプレビューは、高さの上限を300ptに固定（`maxPortraitPreviewContentHeight`）。Small/Medium/Largeに加え、Extra-Largeのような背の高いプレビューがこれを超えて設定欄を圧迫しないようにするための上限で、ネイティブ高さがこれを超える場合のみ縮小される。また幅計測は専用のダミーView（`Color.clear`）を置かず、プレビュー用VStack自体に `.onGeometryChange` を付与して行う（レイアウト上の無駄な余白を避けるため）
- `ExtraLargeWidgetPreview`（`WidgetPreviewViews.swift`）のネイティブ寸法（329 x 540pt）は実機のホーム画面を目視計測した暫定値。Apple公式ドキュメントに正確な寸法の記載がないため、実機の見た目と比較しながら今後調整する前提
- `TodoList.swift`・`Todo.swift`・`WidgetTheme.swift` はメインアプリ（`todo-list`）・ウィジェット（`TodoListWidgetExtension`）両ターゲットに含める
- ウィジェットテーマは `WidgetTheme`（`Codable & Sendable`）として App Group の UserDefaults（キー: `widgetThemes`）に JSON 保存
- テーマの色は `ColorComponents`（RGBA）で保存。`nil` の場合はシステムカラー（自動）を使用
- チェックボックスのデザインは `WidgetCheckboxStyleValue` enum（10種類）で管理し、テーマに含めて保存
- ウィジェットは `@Environment(\.widgetRenderingMode)` で `.accented` モードを検出し、iOS 26 Liquid Glass に対応
- ウィジェットプレビュー用ビュー（`WidgetPreviewViews.swift`）は WidgetKit 専用 API を使わず、メインアプリのみのターゲットに含める。`WidgetPreviewData` のサンプルデータは `NSLocalizedString` でローカライズ済み
- ウィジェット Extension は独自バンドルを持つため、`todo-list/` の `Localizable.strings` とは別に `TodoListWidget/en.lproj/` と `TodoListWidget/ja.lproj/` を管理する。同じキー（`"%lld left"` など）はプレビュー用に `todo-list/` 側にも重複して定義する必要がある
- `Todo` モデルは `dueDate: Date?`・`notificationID: String`・`repeatInterval: RepeatInterval?`・`repeatIntervalCount: Int`・`repeatWeekdays: [Int]`・`missedCount: Int`・`repeatEndCondition: RepeatEndCondition?`・`repeatEndCount: Int`・`repeatEndDate: Date?`・`repeatOccurrenceCount: Int` を持つ。SwiftData は optional / デフォルト値付きプロパティのライトウェイトマイグレーションを自動処理する
- スキーマバージョン管理は `TodoList.swift` 末尾の `TaskTuneSchemaV1`（`VersionedSchema`）・`TaskTuneMigrationPlan`（`SchemaMigrationPlan`）で行う。`todo_listApp.swift`・`TodoListWidget.swift` の `ModelContainer` 初期化時に `migrationPlan:` として渡している。**型変更・リネームなどライトウェイトマイグレーションで自動対応できない変更を行う場合は、新しい `TaskTuneSchemaV2` を追加し `TaskTuneMigrationPlan.stages` に `MigrationStage` を追加すること（ストアの削除・再作成は行わない）**。過去にあった「スキーマバージョン不一致時にストアを削除して再作成する」ロジックは、既存ユーザーのデータを丸ごと消失させる重大なリスクがあったため撤去済み。`ModelContainer` の作成自体が失敗する回復不能なケースのみ、ストアを削除せず `tasktune-corrupted-<timestamp>.store` にリネーム退避してから空のストアを作り直す
- `RepeatInterval` enum（`Todo.swift` に定義）は `String, Codable, CaseIterable`。`calendarComponent` プロパティで Calendar.Component に変換。`unitLabel(count:)` で単数/複数形のラベルを返す
- `RepeatEndCondition` enum（`Todo.swift` に定義）は `String, Codable`。`.afterCount`（N回繰り返し後に終了）と `.onDate`（特定日以降の次サイクルを停止）の2ケース。終了条件到達時は `todo_listApp.swift` の `stopRepeating` で `repeatInterval` をクリアして非繰り返しTodoに変換する
- `repeatWeekdays` は Calendar の weekday 番号（1=日〜7=土）の配列。Weekly かつ非空の場合に曜日指定繰り返しとして扱う
- `nextWeekdayOccurrence(after:weekdays:time:)` は `Todo.swift` に定義された自由関数。指定曜日リストの次回最近日時を返す
- `nextCycleDate(after:for:)`・`upcomingCycleDates(for:count:)` も `Todo.swift` の自由関数。前者は次サイクル日時、後者は終了条件・完了状態を尊重して未来サイクル日時を最大 N 件返す（通知の先読みスケジュールに使用）
- 通知は `NotificationManager`（`@MainActor` シングルトン）が一元管理。`UNUserNotificationCenterDelegate` を実装してフォアグラウンド時もバナー表示。通知の `userInfo` に `notificationID`・`listID`（`TodoList.externalID`）・`listTitle` を埋め込み、バナータップ時は `.openList` 通知で `ListsView` に渡して `listID` で該当リストを開く（アップデート前に登録された通知は `listID` を持たないため、`listTitle` をアップデート時点のリスト名〈`legacyTitle`〉と照合）。「Mark Complete」アクション（カテゴリ `TODO_DUE`）で通知から直接完了し、再 `schedule(for:)` で現サイクルを抑止
- 繰り返しTodoの通知IDスキームは `"\(notificationID)_\(index)"`（index は 0..N-1 のサイクル先読み順）。`cancel(for:)` は新旧スキーム互換のため `_0..N-1` と旧曜日番号 `_1..7` を両方キャンセル
- 繰り返しTodoの自動前進ロジックは `todo_listApp.swift` の `advanceOverdueRepeatingTodos(in:)` 関数で実装。`nextCycleDate` を使い曜日指定/インターバル両対応で過ぎたサイクル数を `cycles` としてカウント。dueDate が未来でも各 todo について `schedule(for:)` を呼び出し、発火済み通知の補充（top-up）を行う。対象Todoは全件取得してから `.filter` で絞り込んでいる。iOS 26 では `#Predicate` 内で optional enum（`repeatInterval`）を使うとクラッシュするための回避策で、iOS 26 サポートを終了する時に `#Predicate` での絞り込みに書き換える
- `WeekdaySelectorView` は曜日選択 UI コンポーネント。各曜日を `.glassEffect(in: Circle())` で Liquid Glass スタイルで表示。選択時は `.regular.tint(アクセントカラー)` で色付きガラス（未選択時は `.regular`）。`DragGesture` でプレス状態を管理し、プレス中は `scaleEffect(1.18)` + `spring(bounce: 0.6)` でバウンス
- `AddTodoView`・`EditTodoView`・`ListReminderView` のシート高さはいずれも内部の `selectedDetent` で動的に切り替え（340pt / 600pt / 700pt）。期日・リマインダーなし=340、あり=600、繰り返し+終了条件値あり=700
- `TodoList` モデルはリマインダー用プロパティ（`reminderEnabled`・`reminderTime`・`reminderRepeatInterval`・`reminderRepeatIntervalCount`・`reminderWeekdays`・`reminderRepeatEndCondition`・`reminderRepeatEndCount`・`reminderRepeatEndDate`・`reminderOccurrenceCount`・`reminderLastScheduledCount`・`reminderNotificationID`）を持つ。SwiftData のライトウェイトマイグレーションで自動対応
- `TodoList.externalID`（`String = UUID().uuidString`）は、ウィジェット・URL・通知などアプリの外からリストを参照するための固定UUID。リスト名は変更されうるため、外部からの照合には名前ではなくこちらを使う。後付けのプロパティのため既存リストは全件同じ値になる（`reminderNotificationID` と同じ問題）ので、`TodoList.repairDuplicateExternalIDs(in:)` で重複を振り直す。アップデート後にアプリより先にウィジェットがストアを開く場合もあるため、メインアプリ（`todo_listApp.swift`）・ウィジェット（`TodoListWidget.swift` の `makeModelContainer()`）の両方で `ModelContainer` 作成直後に呼ぶ（2026-11-28追加）
- `TodoList.legacyTitle`（`String?`）は、1.1以前のウィジェット設定・通知・URLなどリスト名しか持たない旧形式の参照を照合するための、アップデート時点のリスト名。アップデート前から存在するリストはマイグレーションで nil になり、`TodoList.recordLegacyTitles(in:)` がその時点の `title` を記録する。アップデート後に作成したリストは `init` で `""` を入れ、記録対象にも照合対象にもならない。リスト名の変更にはアップデート後のアプリを開く必要があるため、最初の起動時点のリスト名は旧形式の参照が持つリスト名と一致する。`repairDuplicateExternalIDs` と同じく、メインアプリ・ウィジェットの両方で `ModelContainer` 作成直後に呼ぶ。照合は `TodoList.matchingLegacyTitle(_:in:)` に集約し、現在のリスト名では照合しない（名前変更後に別のリストを誤って表示しないため）（2026-12-06追加）
- リストリマインダーの通知IDスキームは `"list_reminder_\(list.reminderNotificationID)"`（単発）・`"list_reminder_\(list.reminderNotificationID)_\(index)"`（繰り返し）・`"list_reminder_\(list.reminderNotificationID)_\(weekday)_\(index)"`（Weekly曜日指定）。`reminderNotificationID`（`String = UUID().uuidString`）は通知ID専用の固定UUIDで、`Todo.notificationID` と同じ理由（SwiftDataが自動生成する `id`/`PersistentIdentifier` は保存タイミングによって値が変わり得て通知IDの材料には使えない）で追加した。かつては `list.id` を直接使っており、それが原因で同一リマインダーのキャンセルと再登録のIDが食い違い、同一時刻宛ての通知が重複登録される不具合があった（2026-11-22修正）。ただし `reminderNotificationID` は既存モデルへの後付けのため、SwiftData のライトウェイトマイグレーションで `UUID().uuidString` が1回だけ評価され、追加前から存在したリスト全件に同じ値が入る（1.0→1.1 アップデート時に発生。新規作成したリストは別々の値になる）。同じIDだとリマインダー通知が上書き・一括キャンセルされ合うため、フォアグラウンド復帰時に `NotificationManager.repairDuplicateListReminderIDs(lists:)` で重複を検出し、共通IDの通知をキャンセルした上で新しいUUIDを振り直す（直後の `rescheduleAllListReminders` で再登録。振り直し時は `reminderLastScheduledCount` を0に戻し、発火済み件数の誤加算を防ぐ）（2026-11-28修正）。**既存モデルに UUID などの「行ごとに一意であるべき値」を後から追加する場合は、同じく全件同一値になるため必ず振り直し処理を併せて用意すること**。`cancelListReminder` は全パターンを一括キャンセル（pending・配信済み双方を削除。以前は配信済みの削除が漏れており、発火済みの通知が消えずに残り続けていた）。`reminderLastScheduledCount` で前回スケジュール件数を記録し、フォアグラウンド復帰時に発火済み件数を算出して `reminderOccurrenceCount` を更新（After N 終了条件の追跡に使用）
- `NotificationManager.rescheduleAllListReminders(lists:)`（フォアグラウンド復帰のたびに全リスト分呼ばれる）は、先頭で `guard list.reminderEnabled else { continue }` によりリマインダー未使用のリストを即スキップする。リマインダーOFF時点で`cancelListReminder`は既に呼ばれ済みのため、以降のフォアグラウンド復帰でも改めてキャンセルし直す必要はない（無駄な64件ぶんのID生成・通知API呼び出しを避けるための最適化、2026-11-22追加）
- Weekly複数曜日指定のリストリマインダーは、各曜日ごとの候補日をまとめてから日付順にソートし、最後に必要件数へ絞り込む（`upcomingListReminderDates`）。以前は曜日ごとに件数上限ぶん確保してから曜日順のまま先頭を切り詰めており、選択曜日のうち早い番号の曜日にしか実質登録されない不具合があった（2026-11-22修正）
- `WeekdaySelectorView` を使うシートは `.presentationBackground(.background)` が必須（省略すると Liquid Glass が描画されずジェスチャーも正常動作しない）
- `NotificationManager.rebuildAllNotifications(lists:)`：設定画面 → Help画面の「通知のリフレッシュ」ボタンから呼び出す保険機能。通知権限が `.denied` の場合は何もせず `RebuildResult(authorized: false, ...)` を返す。それ以外は `removeAllPendingNotificationRequests()` で保留中の全通知（本アプリ分のみ。通知センターはアプリごとにサンドボックスされているため他アプリへの影響はない）を消去後、全リストの全Todoに対して `schedule(for:)`、各リストに対して `scheduleListReminder(for:)` を呼び直す。Todo・リストのデータ自体は変更せず、通知登録のみをやり直す。`schedule(for:)`・`scheduleListReminder(for:)` は登録を試みた件数（`@discardableResult` の `Int` 戻り値）を返すようになっており、その合計（attempted）と実行後の実際の pending 件数を比較し、少なければ `possiblyIncomplete: true` を返す（iOSのアプリごと通知登録上限64件超過等の検知に使用。`try?` でエラーを握り潰しているため個別の失敗検知はできないが、この差分比較で間接的に検知する）

## シートUI共通仕様

- `AddListView`・`RenameListView` は `presentationDetents([.height(280)])` で固定高さ。`AddTodoView`・`EditTodoView`・`ListReminderView` は設定内容に応じて動的に切り替え（設計方針の `selectedDetent` の項を参照）
- `presentationCornerRadius(20)` で角丸
- Add/Saveボタン：アクセントカラーのフルボタン（未入力時は `Color.primary.opacity(0.06)` 背景 + secondary テキストで控えめに非活性表示）
- Cancelボタン：セカンダリカラーのテキストボタン
