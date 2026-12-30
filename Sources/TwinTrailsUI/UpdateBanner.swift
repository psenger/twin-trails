import SwiftUI

/// Non-modal "gentle reminder" banner shown for scheduled updates when automatic
/// download/install is disabled. Kept free of Sparkle imports.
public struct UpdateBanner: View {
    public let update: AvailableUpdate
    public let onNotes: () -> Void
    public let onSkip: () -> Void
    public let onLater: () -> Void
    public let onUpdate: () -> Void

    public init(
        update: AvailableUpdate,
        onNotes: @escaping () -> Void,
        onSkip: @escaping () -> Void,
        onLater: @escaping () -> Void,
        onUpdate: @escaping () -> Void
    ) {
        self.update = update
        self.onNotes = onNotes
        self.onSkip = onSkip
        self.onLater = onLater
        self.onUpdate = onUpdate
    }

    public var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text("Update available — \(update.version)")
                    .font(.system(size: 13, weight: .semibold))
                Text(update.summary)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 12)
            Button("Notes", action: onNotes)
                .buttonStyle(.borderless)
            Button("Skip") { withAnimation(.snappy, onSkip) }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            Button("Later") { withAnimation(.snappy, onLater) }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            Button("Update", action: onUpdate)
                .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.tint.opacity(0.35)))
        .shadow(color: .black.opacity(0.3), radius: 22, y: 10)
        .frame(maxWidth: 640)
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
    }
}

/// Settings ▸ Updates pane, kept free of Sparkle imports.
public struct UpdateSettingsView: View {
    @Binding public var automaticallyChecksForUpdates: Bool
    @Binding public var automaticallyDownloadsUpdates: Bool
    public let allowsAutomaticUpdates: Bool
    public let canCheckForUpdates: Bool
    public let lastUpdateCheckDate: Date?
    public let skippedVersionLabel: String?
    public let onCheckNow: () -> Void
    public let onClearSkipped: () -> Void
    public let onAppearRefresh: () -> Void

    public init(
        automaticallyChecksForUpdates: Binding<Bool>,
        automaticallyDownloadsUpdates: Binding<Bool>,
        allowsAutomaticUpdates: Bool,
        canCheckForUpdates: Bool,
        lastUpdateCheckDate: Date?,
        skippedVersionLabel: String?,
        onCheckNow: @escaping () -> Void,
        onClearSkipped: @escaping () -> Void,
        onAppearRefresh: @escaping () -> Void
    ) {
        self._automaticallyChecksForUpdates = automaticallyChecksForUpdates
        self._automaticallyDownloadsUpdates = automaticallyDownloadsUpdates
        self.allowsAutomaticUpdates = allowsAutomaticUpdates
        self.canCheckForUpdates = canCheckForUpdates
        self.lastUpdateCheckDate = lastUpdateCheckDate
        self.skippedVersionLabel = skippedVersionLabel
        self.onCheckNow = onCheckNow
        self.onClearSkipped = onClearSkipped
        self.onAppearRefresh = onAppearRefresh
    }

    public var body: some View {
        Form {
            Section("Updates") {
                Toggle("Check for updates automatically", isOn: $automaticallyChecksForUpdates)
                Toggle(isOn: $automaticallyDownloadsUpdates) {
                    Text("Download and install updates automatically")
                    Text("Installs when you quit. Otherwise a banner offers each new version.")
                }
                .disabled(!automaticallyChecksForUpdates || !allowsAutomaticUpdates)

                LabeledContent {
                    Button("Check Now", action: onCheckNow)
                        .disabled(!canCheckForUpdates)
                } label: {
                    TimelineView(.periodic(from: .now, by: 60)) { _ in
                        if let last = lastUpdateCheckDate {
                            Text("Last checked \(last.formatted(.relative(presentation: .named)))")
                        } else {
                            Text("Never checked")
                        }
                    }
                }

                if let skipped = skippedVersionLabel {
                    LabeledContent {
                        Button("Clear Skipped Version", action: onClearSkipped)
                    } label: {
                        Text("Skipped: \(skipped)")
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear(perform: onAppearRefresh)
    }
}
