//
//  TodoListWidget.swift
//  TodoListWidget
//
//  Created by 井上京佳 on 2026/03/28.
//

import WidgetKit
import SwiftUI
import SwiftData
import AppIntents

// MARK: - App Group

private let appGroupID = "group.com.yourname.tasktune"

private func makeModelContainer() throws -> ModelContainer? {
    guard let groupURL = FileManager.default
        .containerURL(forSecurityApplicationGroupIdentifier: appGroupID) else { return nil }
    let storeURL = groupURL.appendingPathComponent("tasktune.store")

    // マイグレーションでは復旧できないほどストアが壊れている場合のみ、
    // 削除せず退避（リネーム）してから空のストアを作り直す
    func quarantineCorruptedStore() {
        let timestamp = Int(Date().timeIntervalSince1970)
        for suffix in ["", "-shm", "-wal"] {
            let url = groupURL.appendingPathComponent("tasktune.store\(suffix)")
            let backupURL = groupURL.appendingPathComponent("tasktune-corrupted-\(timestamp).store\(suffix)")
            try? FileManager.default.moveItem(at: url, to: backupURL)
        }
    }

    let config = ModelConfiguration(url: storeURL)
    let container: ModelContainer
    do {
        container = try ModelContainer(for: TodoList.self, migrationPlan: TaskTuneMigrationPlan.self, configurations: config)
    } catch {
        quarantineCorruptedStore()
        container = try ModelContainer(for: TodoList.self, migrationPlan: TaskTuneMigrationPlan.self, configurations: config)
    }
    let context = ModelContext(container)
    TodoList.repairDuplicateExternalIDs(in: context)
    TodoList.recordLegacyTitles(in: context)
    return container
}

private struct JustCompletedInfo: Codable {
    let listTitle: String
    let todoTitle: String
    let timestamp: Date
}
private let justCompletedKey = "justCompleted"

// MARK: - Complete Todo Intent

struct CompleteTodoIntent: AppIntent {
    static var title: LocalizedStringResource = "Complete Todo"

    @Parameter(title: "List Title")
    var listTitle: String

    @Parameter(title: "Todo Title")
    var todoTitle: String

    /// 対象Todoの notificationID。旧バージョンのウィジェットが描画したボタンには含まれないため optional
    @Parameter(title: "Todo ID")
    var todoID: String?

    init() {}

    init(listTitle: String, todoTitle: String, todoID: String?) {
        self.listTitle = listTitle
        self.todoTitle = todoTitle
        self.todoID = todoID
    }

    func perform() async throws -> some IntentResult {
        guard let container = try makeModelContainer() else { return .result() }
        let context = ModelContext(container)
        let todo: Todo?
        if let todoID {
            let descriptor = FetchDescriptor<Todo>(predicate: #Predicate { $0.notificationID == todoID })
            todo = try context.fetch(descriptor).first(where: { !$0.isCompleted })
        } else {
            // 旧バージョンのウィジェットが描画したボタンはリスト名（アップデート時点の名前）・Todo名で照合する
            let lists = try context.fetch(FetchDescriptor<TodoList>(sortBy: [SortDescriptor(\.sortOrder)]))
            todo = TodoList.matchingLegacyTitle(listTitle, in: lists)?
                .todos.first(where: { $0.title == todoTitle && !$0.isCompleted })
        }
        if let todo {
            todo.isCompleted = true
            todo.missedCount = 0
            try context.save()
            // Save just-completed info for brief visual feedback
            let info = JustCompletedInfo(listTitle: todo.todoList?.title ?? listTitle, todoTitle: todo.title, timestamp: Date())
            if let data = try? JSONEncoder().encode(info) {
                UserDefaults(suiteName: appGroupID)?.set(data, forKey: justCompletedKey)
            }
        }
        return .result()
    }
}

// MARK: - List Names Provider

/// 旧バージョンの `SelectListIntent.listTitle` の選択肢。設定画面には表示しないが、
/// 外すと旧バージョンで保存されたリスト名が読み込まれなくなるため残している

struct ListNamesProvider: DynamicOptionsProvider {
    func results() async throws -> [String] {
        guard let container = try makeModelContainer() else { return [] }
        let context = ModelContext(container)
        let lists = try context.fetch(FetchDescriptor<TodoList>(sortBy: [SortDescriptor(\.sortOrder)]))
        return lists.map(\.title)
    }
}

// MARK: - Todo List Entity

/// ウィジェット設定で選ぶリスト。名前ではなく externalID で保存するため、リスト名を変更しても同じリストを指し続ける
struct TodoListEntity: AppEntity {
    let id: String
    let title: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "List"

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)")
    }

    static var defaultQuery = TodoListEntityQuery()
}

struct TodoListEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [TodoListEntity] {
        let lists = try fetchSortedLists()
        // 削除済みのリストを「該当なし」として返すと、iOS は設定を空にしてウィジェットに渡し、
        // 初期設定の案内が表示されてしまう（編集画面には削除前のリスト名が残ったままで食い違う）。
        // 仮の項目を返すことで fetchEntry 側で「リストが見つかりません」を表示させる
        return identifiers.map { id in
            if let list = lists.first(where: { $0.externalID == id }) {
                return TodoListEntity(id: list.externalID, title: list.title)
            }
            return TodoListEntity(id: id, title: String(localized: "Deleted List"))
        }
    }

    func suggestedEntities() async throws -> [TodoListEntity] {
        try fetchSortedLists().map { TodoListEntity(id: $0.externalID, title: $0.title) }
    }

    private func fetchSortedLists() throws -> [TodoList] {
        guard let container = try makeModelContainer() else { return [] }
        let context = ModelContext(container)
        return try context.fetch(FetchDescriptor<TodoList>(sortBy: [SortDescriptor(\.sortOrder)]))
    }
}

// MARK: - Widget Theme Entity

extension WidgetTheme: AppEntity {
    public static var typeDisplayRepresentation: TypeDisplayRepresentation = "Theme"

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }

    public static var defaultQuery = WidgetThemeEntityQuery()
}

struct WidgetThemeEntityQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [WidgetTheme] {
        let all = WidgetThemeStore.loadAll()
        return identifiers.compactMap { id in all.first { $0.id == id } }
    }

    func suggestedEntities() async throws -> [WidgetTheme] {
        WidgetThemeStore.loadAll()
    }
}

// MARK: - Widget Interaction Mode

enum WidgetInteractionMode: String, AppEnum {
    case interactive
    case readOnly

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Interaction Mode"
    static var caseDisplayRepresentations: [WidgetInteractionMode: DisplayRepresentation] = [
        .interactive: "Tap to Complete",
        .readOnly: "Read Only",
    ]
}

// MARK: - Widget Configuration Intent

struct SelectListIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Widget Settings"
    static var description = IntentDescription("Select a list and theme.")

    @Parameter(title: "List")
    var list: TodoListEntity?

    /// 旧バージョンで設定されたウィジェットの互換用（リスト名で保存されている）。
    /// 設定画面には表示せず（parameterSummary に含めない）、`list` が未設定の場合のみ照合に使う。
    /// optionsProvider は旧バージョンと同じ定義のまま残すこと。外すと保存済みの値が読み込まれず nil になる
    @Parameter(title: "List", optionsProvider: ListNamesProvider())
    var listTitle: String?

    @Parameter(title: "Theme")
    var theme: WidgetTheme?

    @Parameter(title: "Interaction Mode", default: .interactive)
    var interactionMode: WidgetInteractionMode

    static var parameterSummary: some ParameterSummary {
        Summary {
            \.$list
            \.$theme
            \.$interactionMode
        }
    }
}

// MARK: - Entry

struct TodoWidgetEntry: TimelineEntry {
    let date: Date
    let listTitle: String
    let pendingTodos: [String]
    let completedTodos: [String]
    let theme: WidgetTheme
    var showCheckbox: Bool = true
    var justCompletedTitle: String? = nil
    var isSetup: Bool = false
    /// タップ時のディープリンクに使うリストの externalID（案内表示・プレースホルダーでは nil）
    var listID: String? = nil
    /// pendingTodos / completedTodos と同じ並びの Todo.notificationID（完了ボタンの照合用）
    var pendingTodoIDs: [String] = []
    var completedTodoIDs: [String] = []

    var totalPending: Int { pendingTodos.count }
    var totalCompleted: Int { completedTodos.count }

    func pendingTodoID(at index: Int) -> String? {
        pendingTodoIDs.indices.contains(index) ? pendingTodoIDs[index] : nil
    }

    func completedTodoID(at index: Int) -> String? {
        completedTodoIDs.indices.contains(index) ? completedTodoIDs[index] : nil
    }
}

// MARK: - Provider

struct TodoWidgetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TodoWidgetEntry {
        TodoWidgetEntry(
            date: Date(),
            listTitle: "Shopping",
            pendingTodos: ["Milk", "Eggs", "Bread", "Apples", "Butter", "Cheese"],
            completedTodos: ["Juice"],
            theme: .default
        )
    }

    func snapshot(for configuration: SelectListIntent, in context: Context) async -> TodoWidgetEntry {
        fetchEntry(for: configuration)
    }

    func timeline(for configuration: SelectListIntent, in context: Context) async -> Timeline<TodoWidgetEntry> {
        let now = Date()
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: now)!

        let defaults = UserDefaults(suiteName: appGroupID)
        if let data = defaults?.data(forKey: justCompletedKey),
           let info = try? JSONDecoder().decode(JustCompletedInfo.self, from: data),
           now.timeIntervalSince(info.timestamp) < 5 {
            defaults?.removeObject(forKey: justCompletedKey)
            // Entry 1: show just-completed item as checked in its original position
            let flashEntry = fetchEntry(for: configuration, date: now, justCompleted: info)
            // Entry 2: normal state
            let normalEntry = fetchEntry(for: configuration, date: now.addingTimeInterval(0.5))
            return Timeline(entries: [flashEntry, normalEntry], policy: .after(nextUpdate))
        }

        return Timeline(entries: [fetchEntry(for: configuration, date: now)], policy: .after(nextUpdate))
    }

    private func fetchEntry(for configuration: SelectListIntent, date: Date = Date(), justCompleted: JustCompletedInfo? = nil) -> TodoWidgetEntry {
        let theme = configuration.theme ?? WidgetThemeStore.loadAll().first ?? .default

        func messageEntry(_ lines: [String]) -> TodoWidgetEntry {
            var messageTheme = theme
            messageTheme.showRemainingCount = false
            messageTheme.showCompletedCount = false
            return TodoWidgetEntry(
                date: date,
                listTitle: "Todo List",
                pendingTodos: lines,
                completedTodos: [],
                theme: messageTheme,
                showCheckbox: false,
                isSetup: true
            )
        }

        guard configuration.list != nil || configuration.listTitle != nil else {
            return messageEntry([
                "① Long press the widget",
                "② Tap \"Edit Widget\"",
                "③ Set list & theme",
                "Themes can be created in Settings",
            ])
        }
        do {
            guard let container = try makeModelContainer() else { throw NSError(domain: "Widget", code: 0) }
            let context = ModelContext(container)
            let lists = try context.fetch(FetchDescriptor<TodoList>(sortBy: [SortDescriptor(\.sortOrder)]))
            // 現行の設定は externalID、旧バージョンで設定されたウィジェットはアップデート時点のリスト名（legacyTitle）で照合する。
            // 見つからない場合に別のリストを代わりに表示すると誤操作につながるため、案内を表示する
            let list: TodoList?
            if let id = configuration.list?.id {
                list = lists.first(where: { $0.externalID == id })
            } else {
                list = TodoList.matchingLegacyTitle(configuration.listTitle, in: lists)
            }
            guard let list else {
                return messageEntry([
                    "List not found",
                    "Edit the widget and choose a list again",
                ])
            }

            let sorted = list.todos.sorted { $0.sortOrder < $1.sortOrder }
            var pending = sorted.filter { !$0.isCompleted }
            var completed = sorted.filter { $0.isCompleted }
            var justCompletedTitle: String? = nil

            if let jc = justCompleted,
               jc.listTitle == list.title,
               let jcTodo = completed.first(where: { $0.title == jc.todoTitle }) {
                // Re-insert the just-completed item at its original sort position
                let insertIdx = sorted.prefix(while: { $0.sortOrder < jcTodo.sortOrder }).filter { !$0.isCompleted }.count
                pending.insert(jcTodo, at: min(insertIdx, pending.count))
                completed.removeAll { $0 === jcTodo }
                justCompletedTitle = jc.todoTitle
            }

            return TodoWidgetEntry(
                date: date,
                listTitle: list.title,
                pendingTodos: pending.map(\.title),
                completedTodos: completed.map(\.title),
                theme: theme,
                showCheckbox: configuration.interactionMode == .interactive,
                justCompletedTitle: justCompletedTitle,
                listID: list.externalID,
                pendingTodoIDs: pending.map(\.notificationID),
                completedTodoIDs: completed.map(\.notificationID)
            )
        } catch {
            print("[TodoListWidget] fetchEntry failed: \(error)")
        }
        return TodoWidgetEntry(
            date: date,
            listTitle: "Todo",
            pendingTodos: [],
            completedTodos: [],
            theme: theme,
            showCheckbox: configuration.interactionMode == .interactive
        )
    }
}

// MARK: - Todo Row View

struct TodoRowView: View {
    let title: String
    let listTitle: String
    var todoID: String? = nil
    let isCompleted: Bool
    let theme: WidgetTheme
    var showCheckbox: Bool = true

    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        rowContent
    }

    private var checkbox: some View {
        Image(systemName: isCompleted ? theme.checkboxStyle.completedIcon : theme.checkboxStyle.pendingIcon)
            .font(theme.iconFont)
            .foregroundStyle(isCompleted ? checkboxCompletedColor : checkboxPendingColor)
    }

    private var interactiveCheckbox: some View {
        Button(intent: CompleteTodoIntent(listTitle: listTitle, todoTitle: title, todoID: todoID)) {
            checkbox
        }
        .buttonStyle(.plain)
    }

    private var checkboxPendingColor: Color {
        renderingMode == .accented ? .primary : theme.accentColor
    }
    private var checkboxCompletedColor: Color {
        renderingMode == .accented ? .secondary : theme.secondaryTextColor
    }

    private var rowContent: some View {
        HStack(spacing: 8) {
            if showCheckbox && theme.checkboxPosition == .leading {
                isCompleted ? AnyView(checkbox) : AnyView(interactiveCheckbox)
            }
            Text(title)
                .font(theme.itemFont)
                .lineLimit(1)
                .foregroundStyle(isCompleted
                    ? (renderingMode == .accented ? Color.secondary : theme.secondaryTextColor)
                    : (renderingMode == .accented ? Color.primary : theme.textColor))
                .strikethrough(isCompleted)
            Spacer()
            if showCheckbox && theme.checkboxPosition == .trailing {
                isCompleted ? AnyView(checkbox) : AnyView(interactiveCheckbox)
            }
        }
        .padding(.vertical, theme.rowHeight.verticalPadding)
    }
}

// MARK: - Widget Header View

struct WidgetHeaderView: View {
    let entry: TodoWidgetEntry

    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.widgetFamily) private var widgetFamily

    var body: some View {
        HStack {
            Text(entry.listTitle)
                .font(entry.theme.headerFont)
                .foregroundStyle(renderingMode == .accented ? Color.primary : entry.theme.textColor)
                .lineLimit(1)
            Spacer()
            if widgetFamily == .systemSmall {
                compactCountView
            } else {
                fullCountView
            }
        }
        .padding(.bottom, 1)
    }

    @ViewBuilder
    private var compactCountView: some View {
        HStack(spacing: 4) {
            if entry.theme.showRemainingCount {
                HStack(spacing: 2) {
                    Image(systemName: entry.theme.checkboxStyle.pendingIcon)
                    Text("\(entry.totalPending)")
                }
                .font(.caption2)
                .foregroundStyle(renderingMode == .accented ? Color.secondary : entry.theme.secondaryTextColor)
            }
            if entry.theme.showCompletedCount {
                HStack(spacing: 2) {
                    Image(systemName: entry.theme.checkboxStyle.completedIcon)
                    Text("\(entry.totalCompleted)")
                }
                .font(.caption2)
                .foregroundStyle(renderingMode == .accented ? Color(.tertiaryLabel) : entry.theme.tertiaryTextColor)
            }
        }
    }

    @ViewBuilder
    private var fullCountView: some View {
        HStack(spacing: 6) {
            if entry.theme.showRemainingCount {
                Text("\(entry.totalPending) left")
                    .font(.caption)
                    .foregroundStyle(renderingMode == .accented ? Color.secondary : entry.theme.secondaryTextColor)
            }
            if entry.theme.showCompletedCount {
                Text("\(entry.totalCompleted) done")
                    .font(.caption)
                    .foregroundStyle(renderingMode == .accented ? Color(.tertiaryLabel) : entry.theme.tertiaryTextColor)
            }
        }
    }
}

// MARK: - Widget Layout Constants

private enum WidgetItemAreaHeight {
    // Usable item area heights after subtracting padding, header, and divider
    // Small:  ~155 - 24 (v-padding) - 18 (header) - 2 (divider) ≈ 111
    // Medium: ~158 - 24 (v-padding) - 14 (header) - 3 (divider) ≈ 114 (note: system height differs from preview)
    static let small: CGFloat = 111
    static let medium: CGFloat = 114
}

// MARK: - Small Widget View

struct SmallWidgetView: View {
    let entry: TodoWidgetEntry

    @Environment(\.widgetRenderingMode) private var renderingMode

    private var maxItemCount: Int {
        max(1, Int(WidgetItemAreaHeight.small / entry.theme.estimatedRowHeight))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeaderView(entry: entry)
            Divider().padding(.bottom, 1)
            pendingList
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .containerBackground(for: .widget) {
            entry.theme.backgroundColor
        }
    }

    @ViewBuilder
    private var pendingList: some View {
        if entry.isSetup {
            setupMessageView
        } else {
            normalPendingList
        }
    }

    private var setupMessageView: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(entry.pendingTodos.enumerated()), id: \.offset) { index, line in
                let isHint = index == entry.pendingTodos.count - 1
                Text(LocalizedStringKey(line))
                    .font(isHint ? .caption2 : .caption)
                    .foregroundStyle(isHint
                        ? (renderingMode == .accented ? Color.secondary : entry.theme.secondaryTextColor)
                        : (renderingMode == .accented ? Color.primary : entry.theme.textColor))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var normalPendingList: some View {
        let toShow = Array(entry.pendingTodos.prefix(maxItemCount))
        let remaining = entry.totalPending - toShow.count
        return VStack(alignment: .leading, spacing: 0) {
            if entry.pendingTodos.isEmpty {
                HStack {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(entry.theme.accentColor)
                    Text("All done!").font(.caption).foregroundStyle(entry.theme.secondaryTextColor)
                }
            } else {
                ForEach(Array(toShow.enumerated()), id: \.offset) { index, title in
                    TodoRowView(title: title, listTitle: entry.listTitle, todoID: entry.pendingTodoID(at: index), isCompleted: title == entry.justCompletedTitle, theme: entry.theme, showCheckbox: entry.showCheckbox)
                }
                if remaining > 0 {
                    Text("+ \(remaining) more")
                        .font(.caption2)
                        .foregroundStyle(renderingMode == .accented ? Color(.tertiaryLabel) : entry.theme.tertiaryTextColor)
                        .padding(.top, 2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Medium Widget View

struct MediumWidgetView: View {
    let entry: TodoWidgetEntry

    private var maxItemCount: Int {
        max(1, Int(WidgetItemAreaHeight.medium / entry.theme.estimatedRowHeight))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeaderView(entry: entry)
            Divider().padding(.bottom, 1)
            pendingList
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .containerBackground(for: .widget) {
            entry.theme.backgroundColor
        }
    }

    @ViewBuilder
    private var pendingList: some View {
        if entry.isSetup {
            setupMessageView
        } else {
            normalPendingList
        }
    }

    private var setupMessageView: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(entry.pendingTodos.enumerated()), id: \.offset) { index, line in
                let isHint = index == entry.pendingTodos.count - 1
                Text(LocalizedStringKey(line))
                    .font(isHint ? .caption : .subheadline)
                    .foregroundStyle(isHint ? entry.theme.secondaryTextColor : entry.theme.textColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var normalPendingList: some View {
        let toShow = Array(entry.pendingTodos.prefix(maxItemCount))
        let remaining = entry.totalPending - toShow.count

        VStack(alignment: .leading, spacing: 0) {
            if entry.pendingTodos.isEmpty {
                HStack {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(entry.theme.accentColor)
                    Text("All done!").font(.subheadline).foregroundStyle(entry.theme.secondaryTextColor)
                }
            } else {
                ForEach(Array(toShow.enumerated()), id: \.offset) { index, title in
                    TodoRowView(title: title, listTitle: entry.listTitle, todoID: entry.pendingTodoID(at: index), isCompleted: title == entry.justCompletedTitle, theme: entry.theme, showCheckbox: entry.showCheckbox)
                }
                if remaining > 0 {
                    Text("+ \(remaining) more")
                        .font(.caption)
                        .foregroundStyle(entry.theme.tertiaryTextColor)
                        .padding(.top, 2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Large Widget View

struct LargeWidgetView: View {
    let entry: TodoWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeaderView(entry: entry)
            Divider().padding(.bottom, 8)
            if entry.isSetup {
                setupMessageView
            } else {
                GeometryReader { proxy in
                    normalTodoList(availableHeight: proxy.size.height)
                }
            }
        }
        .padding()
        .containerBackground(for: .widget) {
            entry.theme.backgroundColor
        }
    }

    private var setupMessageView: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(entry.pendingTodos.enumerated()), id: \.offset) { index, line in
                let isHint = index == entry.pendingTodos.count - 1
                Text(LocalizedStringKey(line))
                    .font(isHint ? .caption : .subheadline)
                    .foregroundStyle(isHint ? entry.theme.secondaryTextColor : entry.theme.textColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func normalTodoList(availableHeight: CGFloat) -> some View {
        let showCompletedSection = entry.theme.showCompleted && !entry.completedTodos.isEmpty
        let rowH = entry.theme.estimatedRowHeight
        let totalRows = max(1, Int(availableHeight / rowH))
        // Pendingを優先し、実際に使う行数だけ確保。余った分はCompletedに回す
        let pendingCount = entry.theme.showCompleted ? min(entry.pendingTodos.count, totalRows) : totalRows
        let completedCount = entry.theme.showCompleted ? max(0, totalRows - pendingCount) : 0
        let pendingToShow = Array(entry.pendingTodos.prefix(pendingCount))
        let remaining = entry.totalPending - pendingToShow.count

        VStack(alignment: .leading, spacing: 0) {
            if entry.pendingTodos.isEmpty && !showCompletedSection {
                HStack {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(entry.theme.accentColor)
                    Text("All done!").font(.subheadline).foregroundStyle(entry.theme.secondaryTextColor)
                }
            } else {
                ForEach(Array(pendingToShow.enumerated()), id: \.offset) { index, title in
                    TodoRowView(title: title, listTitle: entry.listTitle, todoID: entry.pendingTodoID(at: index), isCompleted: title == entry.justCompletedTitle, theme: entry.theme, showCheckbox: entry.showCheckbox)
                }
                if remaining > 0 {
                    Text("+ \(remaining) more")
                        .font(.caption)
                        .foregroundStyle(entry.theme.tertiaryTextColor)
                        .padding(.top, 2)
                }
                if entry.theme.showCompleted {
                    Divider().padding(.vertical, 8)
                    if showCompletedSection {
                        ForEach(Array(entry.completedTodos.prefix(completedCount).enumerated()), id: \.offset) { index, title in
                            TodoRowView(title: title, listTitle: entry.listTitle, todoID: entry.completedTodoID(at: index), isCompleted: true, theme: entry.theme, showCheckbox: entry.showCheckbox)
                        }
                    } else {
                        Text("No completed tasks")
                            .font(.caption)
                            .foregroundStyle(entry.theme.tertiaryTextColor)
                            .padding(.top, 2)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Entry View

struct TodoWidgetEntryView: View {
    var entry: TodoWidgetEntry
    @Environment(\.widgetFamily) var family

    /// リスト名は「/」「%」などを含みうるため、URLにはリストの externalID を載せる
    private var widgetURL: URL? {
        entry.listID.flatMap { URL(string: "tasktune://list/\($0)") }
    }

    var body: some View {
        if #available(iOS 27.0, *), family == .systemExtraLargePortrait {
            LargeWidgetView(entry: entry)
                .widgetURL(widgetURL)
        } else {
            switch family {
            case .systemSmall:
                SmallWidgetView(entry: entry)
                    .widgetURL(widgetURL)
            case .systemLarge:
                LargeWidgetView(entry: entry)
                    .widgetURL(widgetURL)
            default:
                MediumWidgetView(entry: entry)
                    .widgetURL(widgetURL)
            }
        }
    }
}

// MARK: - Widget

struct TodoListWidget: Widget {
    let kind = "TodoListWidget"

    private var supportedFamiliesList: [WidgetFamily] {
        var families: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge]
        if #available(iOS 27.0, *) {
            families.append(.systemExtraLargePortrait)
        }
        return families
    }

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectListIntent.self, provider: TodoWidgetProvider()) { entry in
            TodoWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("TaskTune")
        .description("Customize the list and theme.")
        .supportedFamilies(supportedFamiliesList)
        .contentMarginsDisabled()
    }
}
