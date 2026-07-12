import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

/// All settings in one calm, grouped form: General (sync behaviour),
/// Obsidian (vault + template editor with live preview), and Anki.
struct SettingsView: View {
    var body: some View {
        Form {
            GeneralSettingsSection()
            ObsidianSettingsSection()
            AnkiSettingsSection()
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Color.paper)
    }
}

// MARK: - General

private struct GeneralSettingsSection: View {
    @AppStorage(SettingsKeys.autoSyncOnConnect) private var autoSync = true
    @AppStorage(SettingsKeys.syncHighlights) private var syncHighlights = true
    @AppStorage(SettingsKeys.syncVocabulary) private var syncVocabulary = true
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?

    var body: some View {
        Section("General") {
            Toggle("Sync automatically when the Kobo is plugged in", isOn: $autoSync)
            Toggle("Sync highlights to Obsidian", isOn: $syncHighlights)
            Toggle("Sync vocabulary to Anki", isOn: $syncVocabulary)
            Toggle("Launch KoboSync at login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, enabled in
                    do {
                        if enabled {
                            try SMAppService.mainApp.register()
                        } else {
                            try SMAppService.mainApp.unregister()
                        }
                        loginItemError = nil
                    } catch {
                        loginItemError = error.localizedDescription
                        launchAtLogin = SMAppService.mainApp.status == .enabled
                    }
                }
            if let loginItemError {
                Text(loginItemError)
                    .font(Type.chrome(11))
                    .foregroundStyle(.orange)
            }
        }
    }
}

// MARK: - Obsidian

private struct ObsidianSettingsSection: View {
    @AppStorage(SettingsKeys.vaultPath) private var vaultPath = ""
    @AppStorage(SettingsKeys.vaultSubfolder) private var subfolder = "Kobo Highlights"
    @AppStorage(SettingsKeys.obsidianTemplate) private var template = ""
    @State private var pickingVault = false
    @State private var editorExpanded = false

    private var effectiveTemplate: String {
        template.isEmpty ? DefaultTemplate.text : template
    }

    var body: some View {
        Section("Obsidian") {
            LabeledContent("Vault") {
                HStack {
                    Text(vaultPath.isEmpty ? "Not set" : vaultPath)
                        .font(Type.chrome(12))
                        .foregroundStyle(vaultPath.isEmpty ? Color.inkFaint : Color.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Button("Choose…") { pickingVault = true }
                }
            }
            .fileImporter(isPresented: $pickingVault, allowedContentTypes: [.folder]) { result in
                if case .success(let url) = result { vaultPath = url.path }
            }

            TextField("Notes folder inside the vault", text: $subfolder)

            DisclosureGroup("Note template", isExpanded: $editorExpanded) {
                TemplateEditor(template: Binding(
                    get: { effectiveTemplate },
                    set: { template = $0 }))
            }
        }
    }
}

/// Mustache-subset source on the left, live preview styled like a note on the
/// right, click-to-insert variable chips underneath.
private struct TemplateEditor: View {
    @Binding var template: String

    private static let variables = [
        "{{book.title}}", "{{book.titleYaml}}", "{{book.author}}",
        "{{book.highlightCount}}", "{{syncDate}}",
        "{{#highlights}}", "{{/highlights}}", "{{text}}", "{{note}}",
        "{{location}}", "{{date}}", "{{meta}}", "{{colorName}}",
    ]

    private var preview: String {
        TemplateEngine.render(template, context: ObsidianExporter.sampleContext())
    }

    private var templateIsValid: Bool {
        (try? TemplateEngine.validate(template)) != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    editorHeader("Template", valid: templateIsValid)
                    TextEditor(text: $template)
                        .font(.system(size: 12, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.paperInset))
                }
                VStack(alignment: .leading, spacing: 4) {
                    editorHeader("Preview", valid: true)
                    ScrollView {
                        Text(preview)
                            .font(Type.reading(12))
                            .foregroundStyle(Color.ink)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                    }
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.paperRaised))
                }
            }
            .frame(height: 320)

            // Click-to-insert variable chips.
            FlowChips(items: Self.variables) { variable in
                template += variable
            }

            HStack {
                Text("Only the block between the kobo-sync markers is rewritten "
                    + "on re-sync — your own prose in a note survives.")
                    .font(Type.chrome(10))
                    .foregroundStyle(Color.inkFaint)
                Spacer()
                Button("Reset to Default") { template = DefaultTemplate.text }
                    .controlSize(.small)
            }
        }
        .padding(.top, 6)
    }

    private func editorHeader(_ title: String, valid: Bool) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(Type.chrome(10, weight: .semibold))
                .foregroundStyle(Color.inkSecondary)
            if !valid {
                Text("Unbalanced {{#section}} tags")
                    .font(Type.chrome(10))
                    .foregroundStyle(.orange)
            }
        }
    }
}

/// A simple wrapping row of tappable chips.
private struct FlowChips: View {
    let items: [String]
    let onTap: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(items, id: \.self) { item in
                    Button {
                        onTap(item)
                    } label: {
                        Text(item)
                            .font(.system(size: 10, design: .monospaced))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.paperInset))
                            .foregroundStyle(Color.inkSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Anki

private struct AnkiSettingsSection: View {
    @AppStorage(SettingsKeys.ankiMode) private var mode = AnkiMode.ankiConnect.rawValue
    @AppStorage(SettingsKeys.ankiDeck) private var deck = "Kobo::My Words"
    @AppStorage(SettingsKeys.ankiModel) private var model = "Kobo Vocabulary"
    @AppStorage(SettingsKeys.defineWords) private var defineWords = true
    @AppStorage(SettingsKeys.csvExportPath) private var csvPath = ""
    @State private var pickingCSVFolder = false
    @State private var connectionStatus: String?

    var body: some View {
        Section("Anki") {
            Picker("Delivery", selection: $mode) {
                ForEach(AnkiMode.allCases) { mode in
                    Text(mode.label).tag(mode.rawValue)
                }
            }
            .pickerStyle(.segmented)

            TextField("Deck", text: $deck)
            TextField("Note type", text: $model)
            Toggle("Fetch definitions automatically (dictionaryapi.dev)",
                   isOn: $defineWords)

            if mode == AnkiMode.csv.rawValue {
                LabeledContent("CSV folder") {
                    HStack {
                        Text(csvPath.isEmpty ? "Downloads" : csvPath)
                            .font(Type.chrome(12))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Button("Choose…") { pickingCSVFolder = true }
                    }
                }
                .fileImporter(isPresented: $pickingCSVFolder,
                              allowedContentTypes: [.folder]) { result in
                    if case .success(let url) = result { csvPath = url.path }
                }
            } else {
                LabeledContent("Connection") {
                    HStack {
                        if let connectionStatus {
                            Text(connectionStatus).font(Type.chrome(12))
                        }
                        Button("Test") {
                            connectionStatus = "Checking…"
                            Task {
                                do {
                                    let version = try await AnkiConnectClient()
                                        .invoke("version")
                                    await MainActor.run {
                                        connectionStatus =
                                            "Connected (AnkiConnect v\(version.map { "\($0)" } ?? "?"))"
                                    }
                                } catch {
                                    await MainActor.run {
                                        connectionStatus =
                                            "Not reachable — is Anki open with the AnkiConnect add-on?"
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
