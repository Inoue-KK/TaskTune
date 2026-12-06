//
//  TodoList.swift
//  todo-list
//
//  Created by 井上京佳 on 2026/03/26.
//

import Foundation
import SwiftData

@Model
class TodoList {
    var title: String
    var createdAt: Date
    var sortOrder: Int
    @Relationship(deleteRule: .cascade) var todos: [Todo] = []

    var reminderEnabled: Bool = false
    var reminderTime: Date? = nil
    var reminderRepeatInterval: RepeatInterval? = nil
    var reminderRepeatIntervalCount: Int = 1
    /// Weekly 時の曜日指定（Calendar weekday 番号 1=日〜7=土）
    var reminderWeekdays: [Int] = []
    var reminderRepeatEndCondition: RepeatEndCondition? = nil
    var reminderRepeatEndCount: Int = 3
    var reminderRepeatEndDate: Date? = nil
    var reminderOccurrenceCount: Int = 0
    var reminderLastScheduledCount: Int = 0
    /// リストリマインダー通知IDの生成に使う固定のUUID。SwiftDataが自動生成する `id`（PersistentIdentifier）は
    /// 保存前後で値が変わりうるため通知IDの材料には使えず、Todo.notificationID と同様に専用のUUIDを持たせる
    var reminderNotificationID: String = UUID().uuidString
    /// ウィジェット・URL・通知など、アプリの外からリストを参照するための固定のUUID。
    /// リスト名は変更されうるため照合には使わず、こちらを使う
    var externalID: String = UUID().uuidString
    /// 1.1 以前のウィジェット設定・通知はリスト名しか持っていないため、アップデート時点のリスト名を記録しておき、
    /// その後リスト名が変更されても旧形式の参照から同じリストを見つけられるようにする。
    /// nil = アップデート前から存在し未記録、"" = アップデート後に作成されたリスト（旧形式から参照されることはない）
    var legacyTitle: String? = nil

    init(title: String, sortOrder: Int = 0) {
        self.title = title
        self.createdAt = Date()
        self.sortOrder = sortOrder
        self.legacyTitle = ""
    }
}

extension TodoList {
    /// externalID は既存モデルへの後付けのため、追加前から存在したリストには SwiftData のマイグレーションで
    /// 全件同じ初期値が入る。重複しているリストに新しいIDを振り直す。
    /// アプリより先にウィジェットがストアを開く場合もあるため、メインアプリ・ウィジェットの両方から呼ぶ
    static func repairDuplicateExternalIDs(in context: ModelContext) {
        guard let lists = try? context.fetch(FetchDescriptor<TodoList>()) else { return }
        let duplicates = Dictionary(grouping: lists, by: \.externalID).values.filter { $0.count > 1 }
        guard !duplicates.isEmpty else { return }
        for group in duplicates {
            for list in group {
                list.externalID = UUID().uuidString
            }
        }
        try? context.save()
    }

    /// アップデート前から存在するリストに、その時点のリスト名を legacyTitle として記録する。
    /// リスト名の変更にはアップデート後のアプリを開く必要があるため、最初の起動時点のリスト名は
    /// 旧形式のウィジェット設定・通知が保持しているリスト名と一致する。
    /// アプリより先にウィジェットがストアを開く場合もあるため、メインアプリ・ウィジェットの両方から呼ぶ
    static func recordLegacyTitles(in context: ModelContext) {
        guard let lists = try? context.fetch(FetchDescriptor<TodoList>()) else { return }
        let unrecorded = lists.filter { $0.legacyTitle == nil }
        guard !unrecorded.isEmpty else { return }
        for list in unrecorded {
            list.legacyTitle = list.title
        }
        try? context.save()
    }

    /// 旧形式の参照（リスト名）から該当するリストを探す。同名のリストが複数ある場合は、
    /// 旧バージョンと同じく渡された配列の先頭（並び順が先のもの）を返す。
    /// 現在のリスト名では照合しない（リスト名変更後に、別のリストを誤って表示しないため）
    static func matchingLegacyTitle(_ title: String?, in lists: [TodoList]) -> TodoList? {
        guard let title, !title.isEmpty else { return nil }
        return lists.first { $0.legacyTitle == title }
    }
}

// MARK: - Schema Versioning

/// リリース済みアプリの現行スキーマをV1として定義する。
/// 今後 TodoList / Todo のプロパティ追加・型変更・リネームを行う際は、
/// 新しい VersionedSchema（TaskTuneSchemaV2 など）を追加し、
/// TaskTuneMigrationPlan.stages に変換ルール（MigrationStage）を追加すること。
/// これにより端末上のデータを保持したまま安全にスキーマを移行できる
/// （ストアの削除・再作成は行わない）。
enum TaskTuneSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [TodoList.self, Todo.self] }
}

enum TaskTuneMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [TaskTuneSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
