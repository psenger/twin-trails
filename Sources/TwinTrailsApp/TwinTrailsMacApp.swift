import AppKit
import SwiftUI
import TwinTrailsUI

@main
struct TwinTrailsMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @FocusedValue(\.twinTrailsSession) private var session

    var body: some Scene {
        WindowGroup("Twin Trails: A Journey for Two") {
            TwinTrailsRootView()
                .frame(minWidth: 1180, minHeight: 760)
        }
        .defaultSize(width: 1400, height: 880)
        .commands {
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
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
