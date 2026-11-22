//
//  HelpView.swift
//  todo-list
//

import SwiftUI
import SwiftData
import UIKit

struct HelpView: View {
    @Query private var allLists: [TodoList]
    @State private var showRebuildConfirm = false
    @State private var showRebuildDone = false
    @State private var showNotificationDeniedAlert = false
    @State private var rebuildIncomplete = false

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("If you're having notification issues")
                        .font(.headline)
                    Text("This clears all scheduled notifications and recreates them based on your current todos and reminders.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)

                Button {
                    showRebuildConfirm = true
                } label: {
                    Text("Rebuild Notifications")
                }
            } footer: {
                Text("If this doesn't help, please report the issue to the developer.")
            }
        }
        .navigationTitle("Help")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Rebuild Notifications?", isPresented: $showRebuildConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Rebuild") {
                Task {
                    let result = await NotificationManager.shared.rebuildAllNotifications(lists: allLists)
                    if !result.authorized {
                        showNotificationDeniedAlert = true
                    } else {
                        rebuildIncomplete = result.possiblyIncomplete
                        showRebuildDone = true
                    }
                }
            }
        } message: {
            Text("This clears all scheduled notifications and recreates them based on your current todos and reminders.")
        }
        .alert("Notifications Rebuilt", isPresented: $showRebuildDone) {
            Button("OK", role: .cancel) {}
        } message: {
            if rebuildIncomplete {
                Text("You have a lot of todos and reminders, so some notifications may not have been registered.")
            }
        }
        .alert("Notifications Disabled", isPresented: $showNotificationDeniedAlert) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Enable notifications in Settings for this to take effect.")
        }
    }
}

#Preview {
    NavigationStack {
        HelpView()
    }
}
