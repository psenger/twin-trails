import AppKit
import SwiftUI
import TwinTrailsUI

@main
struct TwinTrailsMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @FocusedValue(\.twinTrailsSession) private var session
    @State private var updater = SparkleUpdater()

    var body: some Scene {
        WindowGroup("Twin Trails: A Journey for Two") {
            TwinTrailsRootView()
                .frame(minWidth: 1180, minHeight: 760)
                .overlay(alignment: .bottom) {
                    if let update = updater.available {
                        UpdateBanner(
                            update: update,
                            onNotes: { updater.openReleaseNotes() },
                            onSkip: { updater.skipAvailable() },
                            onLater: { updater.dismissAvailable() },
                            onUpdate: { updater.installAvailable() }
                        )
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.snappy, value: updater.available)
        }
        .defaultSize(width: 1400, height: 880)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") {
                    updater.checkForUpdates()
                }
                .disabled(!updater.canCheckForUpdates)
            }

            CommandGroup(replacing: .undoRedo) {
                Button("Undo Move") {
                    session?.undo()
                }
                .keyboardShortcut("z", modifiers: [.command])
                .disabled(!(session?.canUndo ?? false))

                Button("Redo Move") {
                    session?.redo()
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!(session?.canRedo ?? false))
            }

            CommandGroup(replacing: .newItem) {
                Button("New Game…") {
                    session?.returnToSetup()
                }
                .keyboardShortcut("n", modifiers: [.command])
                .disabled(session == nil)

                Button("Load Game…") {
                    session?.openLoadSheet()
                }
                .keyboardShortcut("o", modifiers: [.command])
                .disabled(session == nil)
            }

            CommandGroup(replacing: .saveItem) {
                Button("Save Game…") {
                    session?.openSaveSheet()
                }
                .keyboardShortcut("s", modifiers: [.command])
                .disabled(!(session?.canSaveGame ?? false))
            }

            CommandGroup(replacing: .help) {
                Button("Twin Trails Rules & Guide") {
                    session?.showingHelp = true
                }
                .keyboardShortcut("/", modifiers: [.command])
            }
        }

        Settings {
            UpdateSettingsView(
                automaticallyChecksForUpdates: $updater.automaticallyChecksForUpdates,
                automaticallyDownloadsUpdates: $updater.automaticallyDownloadsUpdates,
                allowsAutomaticUpdates: updater.allowsAutomaticUpdates,
                canCheckForUpdates: updater.canCheckForUpdates,
                lastUpdateCheckDate: updater.lastUpdateCheckDate,
                skippedVersionLabel: updater.skippedVersionLabel,
                onCheckNow: { updater.checkForUpdates() },
                onClearSkipped: { updater.clearSkippedVersion() },
                onAppearRefresh: { updater.refreshSkippedVersion() }
            )
            .preferredColorScheme(.light)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .aqua)
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
