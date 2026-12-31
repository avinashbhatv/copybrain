import SwiftUI

// MARK: - PreferencesView

/// The Preferences window with tabs for General, Privacy, and Developer settings.
struct PreferencesView: View {
    @StateObject private var viewModel = PreferencesViewModel()

    var body: some View {
        TabView {
            generalTab
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            mappingsTab
                .tabItem {
                    Label("Mappings", systemImage: "text.badge.plus")
                }

            privacyTab
                .tabItem {
                    Label("Privacy", systemImage: "hand.raised")
                }

            developerTab
                .tabItem {
                    Label("Developer", systemImage: "hammer")
                }

            aboutTab
                .tabItem {
                    Label("About", systemImage: "info.circle")
                }
        }
        .frame(width: 520, height: 440)
        .onAppear {
            viewModel.refreshAccessibilityStatus()
            viewModel.startAccessibilityPolling()
        }
        .onDisappear {
            viewModel.stopAccessibilityPolling()
        }
    }

    // MARK: - General Tab

    private var generalTab: some View {
        Form {
            Section("Clipboard History") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Max history size:")
                        Spacer()
                        Text("\(Int(viewModel.maxHistorySize))")
                            .font(.system(.body, design: .monospaced))
                            .foregroundColor(.accentColor)
                    }
                    Slider(value: $viewModel.maxHistorySize, in: 50...2000, step: 50)
                }

                Toggle("Keep history between restarts", isOn: $viewModel.keepHistory)
                Toggle("Deduplicate entries", isOn: $viewModel.deduplicateEnabled)
                Toggle("Also capture files copied in Finder", isOn: $viewModel.copyFilesEnabled)
                Text("Off by default. Copying a file can put its whole contents on the clipboard, which makes history large and slow. Screenshots and images copied from apps always work.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section("Appearance") {
                Picker("Theme:", selection: $viewModel.appearance) {
                    ForEach(AppAppearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            Section("Shortcut") {
                HStack {
                    Text("Open CopyBrain:")
                    Spacer()
                    HotkeyRecorder(combo: $viewModel.hotkey) {
                        viewModel.hotkeyMessage = "Use at least one of ⌘, ⌃ or ⌥ in the shortcut."
                    }
                    .frame(width: 150, height: 24)
                    Button("Reset") { viewModel.hotkey = .default }
                        .disabled(viewModel.hotkey == .default)
                }
                Text(viewModel.hotkeyMessage.isEmpty
                     ? "Click the box, then press the keys you want. Esc cancels. Default is ⇧⌘V."
                     : viewModel.hotkeyMessage)
                    .font(.caption)
                    .foregroundColor(viewModel.hotkeyMessage.isEmpty ? .secondary : .orange)
            }

            Section("System") {
                Toggle("Launch at login", isOn: $viewModel.launchAtLogin)
            }

            Section("Accessibility") {
                HStack {
                    Image(systemName: viewModel.hasAccessibilityPermission ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundColor(viewModel.hasAccessibilityPermission ? .green : .orange)
                    Text(viewModel.hasAccessibilityPermission
                         ? "Accessibility permission granted"
                         : "Accessibility permission required for pasting")
                    Spacer()
                    if !viewModel.hasAccessibilityPermission {
                        Button("Grant Access") {
                            viewModel.requestAccessibility()
                        }
                    }
                    Button("Refresh") {
                        viewModel.refreshAccessibilityStatus()
                    }
                    .font(.caption)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    // MARK: - Mappings Tab

    private var mappingsTab: some View {
        let parsed = viewModel.parsedMappings
        return VStack(alignment: .leading, spacing: 8) {
            Text("Type a key in CopyBrain's search and its value appears at the top — press ↵ to paste it.")
                .font(.callout)

            TextEditor(text: $viewModel.mappingsText)
                .font(.system(size: 12, design: .monospaced))
                .frame(minHeight: 200)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))

            Group {
                Text("One per line:  key=value     (# starts a comment, \\n = line break)")
                Text("Example:  mail=me@example.com    url=https://10.0.0.1/some/very/long/path")
            }
            .font(.caption)
            .foregroundColor(.secondary)

            HStack(spacing: 12) {
                Label("\(parsed.entries.count) mapping\(parsed.entries.count == 1 ? "" : "s")", systemImage: "checkmark.circle")
                    .foregroundColor(.secondary)
                if !parsed.invalidLines.isEmpty {
                    Label("Line \(parsed.invalidLines.map(String.init).joined(separator: ", ")) needs key=value", systemImage: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                }
                if !parsed.duplicateKeys.isEmpty {
                    Label("Duplicate: \(parsed.duplicateKeys.joined(separator: ", "))", systemImage: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                }
            }
            .font(.caption)

            Text("Variables work in mappings and snippets: {{date}}  {{time}}  {{datetime}}  {{weekday}}  {{uuid}}  {{timestamp}}  {{clipboard}}   Formats: {{date:dd MMM yyyy}}   Literal: \\{{date}}")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack {
                Button("Export…") { ShareService.shared.export() }
                Button("Import…") { ShareService.shared.importPack() }
                Text("Share mappings and snippets with teammates as a file.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text("Values are stored as plain text on this Mac — avoid keeping critical secrets here.")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(16)
    }

    // MARK: - Privacy Tab

    private var privacyTab: some View {
        Form {
            Section("Sensitive Items") {
                Text("Right-click an entry and choose Mark as Sensitive. Its text is masked in lists, left out of search, and cannot be transformed or compared. When pasted it is flagged as concealed for other clipboard tools.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Picker("Clear clipboard after pasting:", selection: $viewModel.sensitiveClearSeconds) {
                    Text("Never").tag(0)
                    Text("15 seconds").tag(15)
                    Text("30 seconds").tag(30)
                    Text("1 minute").tag(60)
                    Text("2 minutes").tag(120)
                }
                Toggle("Ask for Touch ID or password before pasting", isOn: $viewModel.requireAuthForSensitive)
                Text("Sensitive items are masked, not encrypted: they are still stored as plain text on this Mac.")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Section("Ignored Applications") {
                Text("Clipboard content from these apps will not be recorded.")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack {
                    TextField("Bundle ID (e.g., com.1password.app)", text: $viewModel.newIgnoredApp)
                        .textFieldStyle(.roundedBorder)
                    Button("Add") {
                        viewModel.addIgnoredApp()
                    }
                    .disabled(viewModel.newIgnoredApp.isEmpty)

                    Menu("Pick App") {
                        ForEach(viewModel.getRunningApps(), id: \.bundleId) { app in
                            Button("\(app.name) — \(app.bundleId)") {
                                viewModel.addRunningApp(app.bundleId)
                            }
                        }
                    }
                }

                if viewModel.ignoredApps.isEmpty {
                    Text("No apps ignored")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    List {
                        ForEach(viewModel.ignoredApps, id: \.self) { app in
                            HStack {
                                Text(app)
                                    .font(.system(.body, design: .monospaced))
                                Spacer()
                            }
                        }
                        .onDelete(perform: viewModel.removeIgnoredApp)
                    }
                    .frame(height: 120)
                }
            }

            Section("Exclusion Patterns (Regex)") {
                Text("Content matching these patterns will be ignored (e.g., OTPs, passwords).")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack {
                    TextField("Regex pattern", text: $viewModel.newExclusionPattern)
                        .textFieldStyle(.roundedBorder)
                    Button("Add") {
                        viewModel.addExclusionPattern()
                    }
                    .disabled(viewModel.newExclusionPattern.isEmpty)
                }

                if viewModel.exclusionPatterns.isEmpty {
                    Text("No exclusion patterns")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    List {
                        ForEach(viewModel.exclusionPatterns, id: \.self) { pattern in
                            Text(pattern)
                                .font(.system(.body, design: .monospaced))
                        }
                        .onDelete(perform: viewModel.removeExclusionPattern)
                    }
                    .frame(height: 80)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    // MARK: - Developer Tab

    private var developerTab: some View {
        Form {
            Section("Quick Actions") {
                Text("Right-click any clipboard item to access developer actions:")
                    .font(.caption)
                    .foregroundColor(.secondary)

                VStack(alignment: .leading, spacing: 8) {
                    featureRow(icon: "curlybraces", title: "Copy as JSON Escaped", description: "Escapes special characters for JSON strings")
                    featureRow(icon: "number", title: "Copy as Base64", description: "Encodes content to Base64")
                    featureRow(icon: "scissors", title: "Trim Whitespace", description: "Removes leading/trailing whitespace")
                    featureRow(icon: "link", title: "Open URL", description: "Opens URL items in default browser")
                    featureRow(icon: "app.badge", title: "Reveal Source App", description: "Shows the app where content was copied from")
                }
            }

            Section("Snippets") {
                Text("Save frequently used text as named snippets for quick access.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("Right-click any item → Save as Snippet")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func featureRow(icon: String, title: String, description: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .frame(width: 20)
                .foregroundColor(.accentColor)
            VStack(alignment: .leading) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                Text(description)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - About Tab

    private var aboutTab: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "brain.head.profile")
                .font(.system(size: 48))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.purple, .blue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Text("CopyBrain")
                .font(.system(size: 24, weight: .bold, design: .rounded))

            Text("Your clipboard, secured and supercharged.")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Text("Version 1.0.0")
                .font(.caption)
                .foregroundColor(.secondary)

            Divider()
                .frame(width: 200)

            Text("Built by Avinash Bhat")
                .font(.caption)
                .foregroundColor(.secondary)

            Text("© 2026 - Avinash Bhat")
                .font(.system(size: 11))
                .foregroundColor(.secondary.opacity(0.7))

            Text("Global Hotkey: \(viewModel.hotkey.displayString)")
                .font(.system(size: 12, design: .monospaced))
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(Color.secondary.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 6))

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}
