import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct OpenCodeSessionComposerView: View {
    @ObservedObject var store: OpenCodeSessionStore
    private let startsFocused: Bool
    private let onNewSession: (() -> Void)?
    private let sessionActions: [OpenCodeComposerAction]
    private let restoredMessage: OpenCodeMessageEnvelope?
    private let onRestoreConsumed: (() -> Void)?
    private let screenshotAttachment: OpenCodePromptAttachment?
    private let serverName: String?
    private let keyboardCommandsEnabled: Bool
    @State private var text = ""
    @State private var isShellMode = false
    @State private var didLoadDraft = false
    @State private var draftErrorMessage: String?
    @State private var remoteReferences: [OpenCodePromptFileReference] = []
    @State private var isShowingRemoteFiles = false
    @State private var isShowingAgentPicker = false
    @State private var agentCycleCount = 0
    @State private var attachments: [OpenCodePromptAttachment] = []
    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var isShowingPhotoPicker = false
    @State private var isShowingFileImporter = false
    @State private var isImportingAttachment = false
    @State private var attachmentErrorMessage: String?
    @State private var isShowingModelPicker = false
    @State private var previewAttachment: OpenCodePromptAttachment?
    @State private var didRequestInitialFocus = false
    @StateObject private var dictation = OpenCodeDictationController()
    @State private var isOnScreen = false
    @State private var keyboardRegistration = UUID()
    @Environment(\.openCodeKeyboardRouter) private var keyboardRouter
    @FocusState private var isFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        store: OpenCodeSessionStore,
        startsFocused: Bool = false,
        screenshotAttachment: OpenCodePromptAttachment? = nil,
        serverName: String? = nil,
        onNewSession: (() -> Void)? = nil,
        sessionActions: [OpenCodeComposerAction] = [],
        restoredMessage: OpenCodeMessageEnvelope? = nil,
        onRestoreConsumed: (() -> Void)? = nil,
        keyboardCommandsEnabled: Bool = true
    ) {
        self.store = store
        self.startsFocused = startsFocused
        self.screenshotAttachment = screenshotAttachment
        self.serverName = serverName
        self.onNewSession = onNewSession
        self.sessionActions = sessionActions
        self.restoredMessage = restoredMessage
        self.onRestoreConsumed = onRestoreConsumed
        self.keyboardCommandsEnabled = keyboardCommandsEnabled
    }

    var body: some View {
        composerState
        .sheet(item: $previewAttachment) { attachment in
            OpenCodeAttachmentPreview(attachment: attachment)
        }
        .sheet(isPresented: $isShowingModelPicker) {
            OpenCodeModelPickerView(store: store)
        }
        .sheet(isPresented: $isShowingAgentPicker) {
            OpenCodeAgentPickerView(store: store)
        }
        .onChange(of: restoredMessage) { _, message in
            guard let message else { return }
            restore(message)
            onRestoreConsumed?()
        }
        .photosPicker(
            isPresented: $isShowingPhotoPicker,
            selection: $selectedPhotos,
            maxSelectionCount: max(
                1,
                OpenCodePromptAttachment.maximumCount - attachments.count
            ),
            matching: .images,
            preferredItemEncoding: .current
        )
        .fileImporter(
            isPresented: $isShowingFileImporter,
            allowedContentTypes: [.item],
            allowsMultipleSelection: true,
            onCompletion: importFiles
        )
        .onChange(of: selectedPhotos) { _, items in
            guard !items.isEmpty else { return }
            importPhotos(items)
        }
        .onChange(of: store.modelFailure) { _, failure in
            if failure != nil { isFocused = false }
        }
        .alert(
            "Couldn’t Add Attachment",
            isPresented: Binding(
                get: { attachmentErrorMessage != nil },
                set: { if !$0 { attachmentErrorMessage = nil } }
            ),
            actions: {
                Button("OK", role: .cancel) { attachmentErrorMessage = nil }
            },
            message: {
                Text(attachmentErrorMessage ?? String(localized: "The attachment couldn’t be read."))
            }
        )
    }

    // `body` is cut in three: as a single chain of modifiers the compiler
    // cannot type-check it in reasonable time.
    private var composerPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let draftErrorMessage {
                Text(draftErrorMessage)
                    .font(.cleanCaption)
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("composer-draft-error")
            }
            if isImportingAttachment {
                Text("Adding attachments…")
                    .font(.cleanCaption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("attachment-import-progress")
            }
            if let notice = dictation.notice, !inShellMode {
                Text(notice)
                    .font(.cleanCaption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 8)
                    .accessibilityIdentifier("opencode-dictation-notice")
            }
            if inShellMode { shellModeHeader }
            else { slashSuggestions }
            if !inShellMode, let files = store.remoteFiles {
                OpenCodeRemoteContextView(text: $text, references: $remoteReferences, files: files)
            }
            if !attachments.isEmpty {
                ScrollView(dynamicTypeSize.isAccessibilitySize ? .vertical : .horizontal,
                           showsIndicators: dynamicTypeSize.isAccessibilitySize) {
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(spacing: 8) {
                            ForEach(attachments) { attachmentChip($0) }
                        }
                    } else {
                        HStack(spacing: 8) {
                            ForEach(attachments) { attachmentChip($0) }
                        }
                    }
                }
                .frame(maxHeight: dynamicTypeSize.isAccessibilitySize ? 132 : 80)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Attachments")
            }
            if dictation.isActive, !inShellMode {
                OpenCodeDictationStatusView(dictation: dictation) { dictation.finish() }
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }

            HStack(alignment: .bottom, spacing: 4) {
                if !isExpanded { attachmentButton }
                TextField(inShellMode ? "Shell command" : "Message", text: $text, axis: .vertical)
                    .focused($isFocused)
                    .font(inShellMode ? .cleanMono : nil)
                    .tint(BYOTBrand.interactionTint)
                    .lineLimit(1...(dynamicTypeSize.isAccessibilitySize ? 2 : 6))
                    .padding(.horizontal, 8)
                    .padding(.top, isExpanded ? 6 : 0)
                    .frame(minHeight: isExpanded ? 0 : 44)
                    // Commands are typed exactly; UIKit reads these traits only
                    // when a field gains focus, so each mode gets its own field.
                    .textInputAutocapitalization(inShellMode ? .never : nil)
                    .autocorrectionDisabled(inShellMode)
                    .id(inShellMode)
                    .accessibilityIdentifier("opencode-composer-message")
                    .accessibilityLabel(inShellMode ? "Shell command" : "Message")
                    .submitLabel(inShellMode ? .go : .send)
                    .onSubmit(send)
                    .onKeyPress(.escape) {
                        guard inShellMode else { return .ignored }
                        setShellMode(false, refocus: true)
                        return .handled
                    }
                    // The message field may take Return for itself before the
                    // ⌘↩ shortcut sees it. Sending twice is harmless: the
                    // first send empties the draft.
                    .onKeyPress(.return, phases: .down) { press in
                        guard press.modifiers.contains(.command) else { return .ignored }
                        keyboardCommands?.send?()
                        return .handled
                    }
                if !isExpanded {
                    if showsDictation { dictationButton }
                    submitButton
                }
            }
            .alert(dictation.blocked?.title ?? "", isPresented: Binding(
                get: { dictation.blocked != nil },
                set: { if !$0 { dictation.blocked = nil } }
            ), presenting: dictation.blocked) { block in
                if block.opensSettings {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    Button("Not Now", role: .cancel) {}
                } else {
                    Button("OK", role: .cancel) {}
                }
            } message: { block in
                Text(block.message)
            }
            // The file browser stays reachable with nothing attached, without a
            // row of its own that would open a gap above the message.
            .background {
                if !inShellMode, let files = store.remoteFiles {
                    OpenCodeRemoteContextHost(text: $text, references: $remoteReferences, files: files,
                                              showingPicker: $isShowingRemoteFiles)
                }
            }

            if isExpanded { controlRow }
        }
        .animation(.smooth(duration: BYOTBrand.Motion.composerResize), value: isExpanded)
        .animation(reduceMotion ? nil : .smooth(duration: BYOTBrand.Motion.quick), value: dictation.isActive)
        .sensoryFeedback(trigger: dictation.phase) { old, new in
            if new == .listening { return .start }
            if old != .preparing, new == .idle { return .stop }
            return nil
        }
        .padding(10)
        .background(BYOTBrand.controlSurface, in: RoundedRectangle(cornerRadius: 26))
        .overlay {
            RoundedRectangle(cornerRadius: 26)
                .strokeBorder(BYOTBrand.hairline, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(BYOTBrand.canvas)
    }

    private var composerState: some View {
        composerPanel
        .onAppear {
            loadDraft()
            isOnScreen = true
        }
        .onChange(of: text) { old, new in
            if !inShellMode, store.supportsShell, attachments.isEmpty, remoteReferences.isEmpty,
               OpenCodeShellInput.entersShellMode(from: old, to: new) {
                text = ""
                setShellMode(true, refocus: true)
            }
            dictation.noteEdit(text)
            saveDraft()
        }
        // The microphone never stays open behind another app; the words so far remain.
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { dictation.cancel() }
        }
        .onDisappear {
            dictation.cancel()
            isOnScreen = false
            keyboardRouter?.update(keyboardRegistration, nil)
        }
        .onChange(of: keyboardCommands?.state, initial: true) { _, _ in
            keyboardRouter?.update(keyboardRegistration, keyboardCommands)
        }
        .onChange(of: isShellMode) { _, _ in saveDraft() }
        // A shell draft on a server without the operation becomes a message
        // draft once that is known, rather than a composer that can't send.
        .onChange(of: isShellUnsupported) { _, unsupported in
            if unsupported { isShellMode = false }
        }
        .onChange(of: store.restoredShellCommand) { _, command in
            guard let command else { return }
            // Never overwrite a message typed while the command was running;
            // the failed run's card still shows the command.
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, attachments.isEmpty, remoteReferences.isEmpty {
                text = command
                setShellMode(true, refocus: false)
            }
            store.consumeRestoredShellCommand()
        }
        .onChange(of: store.quotedReply) { _, quote in
            guard let quote else { return }
            // A quote is message text, so the composer leaves shell mode; what
            // was typed stays, above the quote.
            setShellMode(false, refocus: false)
            text = OpenCodeReplyQuote.appending(quote.text, to: text)
            isFocused = true
            store.consumeQuotedReply()
        }
        .onChange(of: remoteReferences) { _, _ in saveDraft() }
        .onChange(of: attachments) { _, _ in saveDraftAttachments() }
        .task {
            guard startsFocused, !didRequestInitialFocus else { return }
            didRequestInitialFocus = true
            await Task.yield()
            guard !Task.isCancelled else { return }
            isFocused = true
        }
    }

    private var draftStore: OpenCodeComposerDraftStore {
        OpenCodeComposerDraftStore(serverID: store.serverID, sessionID: store.session.id,
            directory: store.directory, workspace: store.session.workspaceID)
    }

    private func loadDraft() {
        guard !didLoadDraft else { return }
        do {
            let (draft, savedAttachments) = try draftStore.load()
            text = draft.text
            remoteReferences = draft.references
            attachments = savedAttachments
            isShellMode = draft.isShellMode == true && !isShellUnsupported
        } catch {
            draftErrorMessage = String(localized: "Couldn’t restore this draft from this iPhone.")
        }
        didLoadDraft = true
    }

    private func saveDraft() {
        guard didLoadDraft else { return }
        do {
            try draftStore.save(OpenCodeComposerDraft(text: text, references: remoteReferences,
                                                      isShellMode: isShellMode ? true : nil))
        } catch {
            draftErrorMessage = String(localized: "Couldn’t save this draft. Keep this session open until you send it.")
        }
    }

    private func saveDraftAttachments() {
        guard didLoadDraft else { return }
        do {
            try draftStore.saveAttachments(attachments)
        } catch {
            draftErrorMessage = String(localized: "Couldn’t save draft attachments. Keep this session open until you send them.")
        }
    }

    private var isExpanded: Bool {
        // Dictation keeps the full row so the microphone doesn't move while in use.
        inShellMode || (dictation.isActive && showsDictation) || Self.showsExpandedControls(
            isFocused: isFocused, text: text,
            hasAttachments: !attachments.isEmpty || !remoteReferences.isEmpty
        )
    }

    /// Shell mode only shows once the server's shell operation is confirmed.
    private var inShellMode: Bool { isShellMode && store.supportsShell }

    private var isShellUnsupported: Bool { store.isShellSupportKnown && !store.supportsShell }

    // The composer only carries its knobs while it is in use. Sending clears the
    // draft and releases focus, so the container animates back to the single
    // input row instead of holding the keyboard-height panel open
    // (TestFlight AOZmN-SID8Bh11kUI4sRAT0).
    nonisolated static func showsExpandedControls(isFocused: Bool, text: String,
                                                  hasAttachments: Bool = false) -> Bool {
        isFocused || hasAttachments
            || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // One row of knobs under the message, the way Codex arranges its composer:
    // add, model, agent, and effort lead; send stays at the trailing edge
    // (TestFlight AP61hUE2AovmmO2zq7no_hg). The knobs trade their names for
    // icons until every one of them fits beside the microphone and send
    // (TestFlight AL92ozHEMfBSiCvNBmFR3KQ). Accessibility sizes keep stacking
    // because the labels cannot share a line at those widths.
    @ViewBuilder
    private var controlRow: some View {
        if inShellMode {
            // Model, agent and effort don't apply to a command the server runs directly.
            HStack(spacing: 4) {
                shellToggle
                Spacer(minLength: 8)
                submitButton
            }
        } else if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                // Stacked knobs and the slash list don't both fit above the
                // keyboard at these sizes and were drawn over each other; the
                // knobs come back once a command is picked.
                if !isChoosingSlashCommand {
                    if !store.composerCatalog.agents.isEmpty { agentToggle() }
                    if !store.availableVariants.isEmpty { variantMenu() }
                    modelButton()
                }
                HStack(spacing: 8) {
                    attachmentButton
                    if store.supportsShell { shellToggle }
                    Spacer(minLength: 8)
                    if showsDictation { dictationButton }
                    submitButton
                }
            }
        } else {
            HStack(spacing: 4) {
                // The first arrangement that fits is shown. Scrolling is left
                // for a container too narrow for the icons alone.
                ViewThatFits(in: .horizontal) {
                    ForEach(OpenCodeComposerKnobDensity.allCases, id: \.self) { knobStrip($0) }
                    ScrollView(.horizontal) { knobStrip(.icons) }
                        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if showsDictation { dictationButton }
                submitButton
            }
        }
    }

    private func knobStrip(_ density: OpenCodeComposerKnobDensity) -> some View {
        // Icons sit closer so five of them still fit a 375 pt phone beside the
        // microphone and send.
        HStack(spacing: density == .icons ? 2 : 4) {
            attachmentButton
            if store.supportsShell { shellToggle }
            modelButton(density)
            if !store.composerCatalog.agents.isEmpty { agentToggle(showsName: density.showsAgentName) }
            if !store.availableVariants.isEmpty { variantMenu(showsName: density.showsVariantName) }
        }
    }

    private var hasSendableContent: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (!inShellMode && hasAttachedContext)
    }

    private var hasAttachedContext: Bool { !attachments.isEmpty || !remoteReferences.isEmpty }

    /// The explicit entry point beside `!`: the button reads as on while the
    /// composer runs commands instead of sending messages.
    private var shellToggle: some View {
        Button { setShellMode(!inShellMode, refocus: isFocused) } label: {
            Image(systemName: "terminal")
                .font(.cleanControlIcon)
                .frame(width: 44, height: 44)
                .background(inShellMode ? BYOTBrand.selectedSurface : .clear, in: Circle())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .disabled(!inShellMode && hasAttachedContext)
        .accessibilityLabel("Shell mode")
        .accessibilityValue(inShellMode ? "On" : "Off")
        .accessibilityHint(!inShellMode && hasAttachedContext
            ? "Remove attachments to run a shell command."
            : inShellMode ? "Returns to messages." : "Runs commands on the server instead of messaging the agent.")
        .accessibilityIdentifier("opencode-shell-toggle")
    }

    /// Names where a command will run, since it acts on that machine directly.
    private var shellModeHeader: some View {
        VStack(alignment: .leading, spacing: BYOTBrand.Space.xs) {
            HStack(alignment: .center, spacing: BYOTBrand.Space.sm) {
                Label("Shell", systemImage: "terminal")
                    .font(.cleanCaptionBold)
                if !dynamicTypeSize.isAccessibilitySize { shellLocationText }
                Spacer(minLength: 0)
                Button { setShellMode(false, refocus: isFocused) } label: {
                    Image(systemName: "xmark")
                        .font(.cleanCaptionBold)
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Exit shell mode")
                .accessibilityIdentifier("opencode-shell-exit")
            }
            .accessibilityElement(children: .contain)
            if dynamicTypeSize.isAccessibilitySize { shellLocationText }
            if let reason = store.shellUnavailableReason {
                Text(reason)
                    .font(.cleanCaption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("opencode-shell-unavailable")
            }
        }
        .padding(.leading, 8)
        .accessibilityIdentifier("opencode-shell-header")
    }

    private var shellLocationText: some View {
        Text(shellLocation)
            .font(.cleanCaption)
            .foregroundStyle(.secondary)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
            .truncationMode(.middle)
            // With the keyboard up the composer is squeezed; wrap rather than cut mid-word.
            .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
    }

    private var shellLocation: String {
        let project = URL(fileURLWithPath: store.directory).lastPathComponent
        guard let serverName = serverName?.trimmedNonEmpty else { return String(localized: "Runs in \(project)") }
        return String(localized: "Runs in \(project) on \(serverName)")
    }

    /// `refocus` keeps the keyboard up while the field is rebuilt for its new
    /// keyboard traits. Focus writes land asynchronously, so callers say it.
    private func setShellMode(_ enabled: Bool, refocus: Bool) {
        guard enabled != isShellMode else { return }
        // Commands are typed exactly, so shell mode has no dictation.
        if enabled { dictation.cancel() }
        isShellMode = enabled
        if enabled {
            AccessibilityNotification.Announcement(String(localized: "Shell mode. Commands run on the server.")).post()
        }
        guard refocus else { return }
        Task { @MainActor in
            await Task.yield()
            isFocused = true
        }
    }

    /// Dictation writes messages; shell commands are typed exactly.
    private var showsDictation: Bool { dictation.isSupported && !inShellMode }

    private var dictationButton: some View {
        OpenCodeDictationButton(dictation: dictation) {
            dictation.toggle(text: $text, vocabulary: dictationVocabulary)
        }
    }

    /// Names the recognizer is unlikely to know on its own.
    private var dictationVocabulary: [String] {
        var terms = ["OpenCode", URL(fileURLWithPath: store.directory).lastPathComponent]
        terms += store.composerCatalog.agents.map(\.displayName)
        if let model = store.selectedModel?.modelName { terms.append(model) }
        return terms.filter { !$0.isEmpty }
    }

    private func modelButton(_ density: OpenCodeComposerKnobDensity = .names) -> some View {
        Button(action: showModelPicker) {
            Group {
                if density.showsModelName {
                    HStack(spacing: 6) {
                        Text(store.selectedModel?.modelName ?? store.automaticModelName ?? String(localized: "Automatic"))
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                            .truncationMode(.tail)
                            // Beside icon-only knobs a long name ellipsizes in the
                            // room that is left; asking for this little is what
                            // lets that arrangement count as fitting.
                            .frame(idealWidth: density == .compact ? 64 : nil)
                        Image(systemName: "chevron.down")
                            .imageScale(.small)
                    }
                    .font(.cleanCaptionBold)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44, alignment: .leading)
                } else {
                    Image(systemName: "cpu")
                        .font(.cleanControlIcon)
                        .frame(width: 44, height: 44)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Choose model")
        .accessibilityIdentifier("opencode-model-picker")
        .accessibilityValue(store.selectedModel.map {
            "\($0.modelName), \($0.providerName)"
        } ?? store.automaticModelName.map { String(localized: "Automatic, \($0)") } ?? String(localized: "Automatic"))
    }

    private var attachmentButton: some View {
        Menu {
            if store.remoteFiles != nil {
                Button("Server Files", systemImage: "folder") {
                    isFocused = false
                    isShowingRemoteFiles = true
                }
                .accessibilityIdentifier("opencode-composer-server-files")
            }
            Button("Choose Photo", systemImage: "photo") {
                isShowingPhotoPicker = true
            }
            .disabled(isAtAttachmentLimit)
            Button("Choose File", systemImage: "doc") {
                isShowingFileImporter = true
            }
            .disabled(isAtAttachmentLimit)
#if DEBUG
            if let screenshotAttachment {
                Button("Add Screenshot Fixture", systemImage: "sparkles") {
                    do { try appendAttachments([screenshotAttachment]) }
                    catch { attachmentErrorMessage = error.localizedDescription }
                }
                Button("Add Text Fixture", systemImage: "doc.text") {
                    do {
                        try appendAttachments([OpenCodePromptAttachment(
                            filename: "review-notes.txt", mimeType: "text/plain",
                            data: Data("Review the attachment preview and composer layout.".utf8)
                        )])
                    } catch { attachmentErrorMessage = error.localizedDescription }
                }
            }
#endif
        } label: {
            Group {
                if isImportingAttachment { BYOTActivityGlyph(phase: .loading, size: 18, tint: .secondary) }
                else { Image(systemName: "plus").font(.cleanControlIcon) }
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .foregroundStyle(.primary)
        .accessibilityLabel("Add attachment")
        .accessibilityIdentifier("opencode-composer-add")
        // The menu also opens the server file browser, so the attachment limit
        // disables the importing items instead of the whole control.
        .disabled(isImportingAttachment || (isAtAttachmentLimit && store.remoteFiles == nil))
    }

    private var isAtAttachmentLimit: Bool {
        attachments.count >= OpenCodePromptAttachment.maximumCount
    }

    private var submitButton: some View {
        Button {
            if showsStopControl { stopTurn() }
            else { send() }
        } label: {
            Image(systemName: showsStopControl ? "stop.fill" : (inShellMode ? "return" : "arrow.up"))
                .font(.cleanControlIcon)
                .foregroundStyle(BYOTBrand.primaryActionInk)
                .frame(width: 44, height: 44)
                .background(BYOTBrand.primaryAction, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(showsStopControl ? "Stop the current turn" :
            (inShellMode ? "Run command" : (store.willQueueNextPrompt ? "Queue message" : "Send message")))
        // The header shows why send is dimmed; VoiceOver hears it here. Shell
        // mode already spells its reason out above the field.
        .accessibilityHint(showsStopControl || inShellMode ? "" : (store.promptUnavailableReason ?? ""))
        .accessibilityIdentifier(showsStopControl ? "opencode-composer-stop" : "opencode-composer-send")
        // A stop already on its way keeps its glyph, dimmed, until the server answers.
        // A shell draft waiting on the server's features must not send as a message.
        .disabled(showsStopControl ? !store.canStopTurn
            : (!hasSendableContent || isImportingAttachment || isShellMode != inShellMode
                || (inShellMode ? store.shellUnavailableReason != nil : !store.canSubmitPrompt)))
    }

    private func attachmentChip(_ attachment: OpenCodePromptAttachment) -> some View {
        HStack(spacing: 2) {
            Button {
                isFocused = false
                previewAttachment = attachment
            } label: {
                HStack(spacing: 8) {
                    OpenCodeAttachmentThumbnail(attachment: attachment)
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(attachment.filename)
                            .font(.cleanCaptionBold)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(attachment.formattedByteCount)
                            .font(.cleanCaption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : 160,
                           alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Preview \(attachment.filename)")
            Button {
                attachments.removeAll { $0.id == attachment.id }
            } label: {
                Image(systemName: "xmark")
                    .font(.cleanCaptionBold)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(attachment.filename)")
            .foregroundStyle(.secondary)
            .fixedSize()
        }
        .padding(6)
        .background(BYOTBrand.canvas, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .contain)
    }

    private var showsStopControl: Bool {
        Self.showsStopControl(canStop: store.canStopTurn,
                              isStopping: store.isStoppingTurn && store.status.isActive, text: text,
                              hasAttachments: !attachments.isEmpty || !remoteReferences.isEmpty)
    }

    // The stop control takes the send slot only while the composer is empty;
    // typed text switches back to send/queue so a steering message is never
    // blocked by the stop affordance. It stays while a stop is in flight, so
    // the slot never reads as "send" for a turn that is still running.
    nonisolated static func showsStopControl(
        canStop: Bool, isStopping: Bool = false, text: String, hasAttachments: Bool = false
    ) -> Bool {
        (canStop || isStopping) && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !hasAttachments
    }

    /// ⌘↩ and ⌘. for the conversation on screen. A conversation covered by
    /// another offers neither; one covered by its own sheet or alert also
    /// holds back the root's shortcuts.
    private var keyboardCommands: OpenCodeComposerCommandActions? {
        guard isOnScreen else { return nil }
        guard keyboardCommandsEnabled, !isPresentingSheet else { return OpenCodeComposerCommandActions(isCovered: true) }
        let canSend = Self.sendsFromKeyboard(
            text: text, hasAttachments: !attachments.isEmpty || !remoteReferences.isEmpty,
            canSubmit: store.canSubmitPrompt, isImporting: isImportingAttachment)
        var actions = OpenCodeComposerCommandActions()
        if canSend { actions.send = { sendFromKeyboard() } }
        if store.canStopTurn { actions.stop = { stopTurn() } }
        if store.willQueueNextPrompt { actions.sendTitle = String(localized: "Queue Message") }
        return actions
    }

    private var isPresentingSheet: Bool {
        previewAttachment != nil || isShowingModelPicker || isShowingAgentPicker || isShowingRemoteFiles
            || isShowingPhotoPicker || isShowingFileImporter || attachmentErrorMessage != nil
    }

    // ⌘↩ sends whenever the send button would: a draft with text,
    // attachments or server files, queued while a turn runs.
    nonisolated static func sendsFromKeyboard(text: String, hasAttachments: Bool,
                                              canSubmit: Bool, isImporting: Bool) -> Bool {
        canSubmit && !isImporting
            && (hasAttachments || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    /// A hardware keyboard stays in the message field for the next prompt;
    /// there is no on-screen keyboard to put away.
    private func sendFromKeyboard() {
        let wasFocused = isFocused
        send()
        if wasFocused { isFocused = true }
    }

    private func showModelPicker() {
        isFocused = false
        isShowingModelPicker = true
    }

    private func stopTurn() {
        Task { await store.stopTurn() }
    }

    private func send() {
        guard !isImportingAttachment else { return }
        // What's been heard so far is what gets sent; nothing arrives afterwards.
        dictation.cancel()
        // A command must never fall through to the model as a prompt.
        if isShellMode {
            guard inShellMode, store.runShell(text) else { return }
            text = ""
            setShellMode(false, refocus: false)
            isFocused = false
            return
        }
        let prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if attachments.isEmpty, remoteReferences.isEmpty,
           !store.composerCatalog.commands.contains(where: { "/" + $0.name == prompt }),
           runBuiltin(prompt) { return }
        guard (!prompt.isEmpty || !attachments.isEmpty || !remoteReferences.isEmpty), store.canSubmitPrompt else { return }
        let promptAttachments = attachments
        let promptReferences = remoteReferences
        if store.send(prompt, attachments: promptAttachments, remoteReferences: promptReferences) {
            AgentHaptics.send()
            text = ""
            attachments = []
            remoteReferences = []
            saveDraft()
            saveDraftAttachments()
            isFocused = false
        }
    }

    // The TUI's Tab: one tap moves to the next primary agent (build <-> plan
    // on a stock server) and the chip always names the agent this session will
    // run. Touch and hold lists every agent; the sheet adds descriptions and
    // the inherit-the-session choice.
    @ViewBuilder
    private func agentToggle(showsName: Bool = true) -> some View {
        Group {
            if store.composerCatalog.agents.count > 1 {
                Menu { agentMenuContent } label: { agentToggleLabel(showsName: showsName) } primaryAction: { cycleAgent(.forward) }
            } else {
                Menu { agentMenuContent } label: { agentToggleLabel(showsName: showsName) }
            }
        }
        .foregroundStyle(.primary)
        // Only a tap on this device clicks; server-side switches stay silent.
        .sensoryFeedback(.selection, trigger: agentCycleCount)
        .accessibilityLabel("Agent")
        .accessibilityValue(store.currentAgentName)
        // VoiceOver reaches the full list through the "Choose agent" action,
        // not touch and hold, so the hint names only the tap's result.
        .accessibilityHint(store.nextAgentInCycle.map { "Switches to \($0.displayName)." }
            ?? "Shows the available agents.")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: cycleAgent(.forward)
            case .decrement: cycleAgent(.backward)
            @unknown default: break
            }
        }
        .accessibilityAction(named: "Choose agent") { showAgentPicker() }
        .accessibilityIdentifier("opencode-agent-picker")
    }

    private func agentToggleLabel(showsName: Bool) -> some View {
        Label {
            Text(store.currentAgentName)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .contentTransition(reduceMotion ? .identity : .opacity)
        } icon: {
            Image(systemName: OpenCodeAgentOption.systemImage(for: store.currentAgentID))
                .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
        }
        .composerKnob(showsName: showsName)
        .animation(reduceMotion ? nil : .smooth(duration: BYOTBrand.Motion.quick), value: store.currentAgentID)
    }

    @ViewBuilder
    private var agentMenuContent: some View {
        Picker("Agent", selection: Binding(
            get: { store.currentAgentID ?? "" },
            set: { store.selectAgent($0) }
        )) {
            ForEach(store.composerCatalog.agents) { agent in
                Label(agent.displayName, systemImage: agent.systemImage).tag(agent.id)
            }
        }
        .pickerStyle(.inline)
        Divider()
        Button("All Agents…", systemImage: "list.bullet") { showAgentPicker() }
    }

    private func cycleAgent(_ direction: OpenCodeAgentCycle.Direction) {
        let previous = store.currentAgentID
        store.cycleAgent(direction)
        if store.currentAgentID != previous { agentCycleCount &+= 1 }
    }

    private func showAgentPicker() {
        isFocused = false
        isShowingAgentPicker = true
    }

    private func variantMenu(showsName: Bool = true) -> some View {
        Menu {
            Button { store.selectVariant(nil) } label: {
                Label("Default", systemImage: store.selectedVariant == nil ? "checkmark" : "circle")
            }
            ForEach(store.availableVariants, id: \.self) { variant in
                Button { store.selectVariant(variant) } label: {
                    Label(variant, systemImage: store.selectedVariant == variant ? "checkmark" : "circle")
                }
            }
        } label: {
            Label(store.variantLabel, systemImage: "slider.horizontal.3")
                .lineLimit(1)
                .composerKnob(showsName: showsName)
                // Without its name, a chosen effort still reads as set.
                .background(showsName || store.selectedVariant == nil ? .clear : BYOTBrand.selectedSurface,
                            in: Circle())
        }
        // Composer knobs stay neutral; mint belongs to brand surfaces, not to
        // every control in the input (TestFlight AFLln8T3hkHG3FFblK9JN0k).
        .foregroundStyle(.primary)
        .accessibilityLabel("Model variant")
        .accessibilityValue(store.variantLabel)
        .accessibilityIdentifier("opencode-variant-picker")
    }

    private var builtinActions: [OpenCodeComposerAction] {
        var actions = [OpenCodeComposerAction(name: "model", title: String(localized: "Choose model"), unavailableReason: nil, run: showModelPicker)]
        if let onNewSession {
            actions.append(OpenCodeComposerAction(name: "new", title: String(localized: "New session"), unavailableReason: nil, run: onNewSession))
        }
        return actions + sessionActions
    }

    /// A slash command is being picked: the draft is `/` plus a name, no arguments yet.
    private var isChoosingSlashCommand: Bool {
        !inShellMode && text.hasPrefix("/") && !text.dropFirst().contains(where: \.isWhitespace)
    }

    @ViewBuilder
    private var slashSuggestions: some View {
        if text.hasPrefix("/") {
            let token = String(text.dropFirst().prefix(while: { !$0.isWhitespace }))
            if isChoosingSlashCommand {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(builtinActions.filter { token.isEmpty || $0.name.localizedCaseInsensitiveContains(token) }, id: \.name) { action in
                            Button {
                                guard action.unavailableReason == nil else { return }
                                text = ""
                                isFocused = false
                                action.run()
                            } label: {
                                commandRow(name: action.name, detail: action.unavailableReason ?? action.title, kind: String(localized: "App action"))
                            }
                            .buttonStyle(.plain)
                            .disabled(action.unavailableReason != nil)
                            .accessibilityIdentifier("opencode-command-app-\(action.name)")
                        }
                        ForEach(store.composerCatalog.commands.filter { token.isEmpty || $0.name.localizedCaseInsensitiveContains(token) }) { command in
                            Button {
                                text = "/\(command.name) "
                                isFocused = true
                            } label: {
                                commandRow(name: command.name, detail: command.description ?? String(localized: "Add arguments, then send"),
                                           kind: command.kind == .command ? String(localized: "Server command") : String(localized: "Server skill"))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("opencode-command-\(command.id)")
                        }
                        if let error = store.composerErrorMessage {
                            Text(error).font(.cleanCaption).foregroundStyle(.secondary)
                            Button("Reload commands") { Task { await store.reloadComposerCatalog() } }
                                .font(.cleanCaptionBold)
                                .frame(minHeight: 44)
                        }
                    }
                }
                .frame(maxHeight: dynamicTypeSize.isAccessibilitySize ? 150 : 220)
                // Hold the list's height when the keyboard is up; at accessibility
                // sizes it was squeezed to a single clipped row. 150 leaves the
                // send row above the keyboard with a second command peeking in.
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("opencode-slash-suggestions")
            } else if let invocation = OpenCodeCommandInvocation.parse(text, catalog: store.composerCatalog.commands) {
                Text(invocation.kind == .command
                     ? "/\(invocation.name) · Server command · Add arguments below"
                     : "/\(invocation.name) · Server skill · Add arguments below")
                    .font(.cleanCaption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("opencode-command-arguments")
            }
        }
    }

    private func commandRow(name: String, detail: String, kind: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("/\(name) · \(kind)").font(.cleanCaptionBold)
            Text(detail).font(.cleanCaption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func runBuiltin(_ prompt: String) -> Bool {
        guard let action = builtinActions.first(where: { "/" + $0.name == prompt }) else { return false }
        guard action.unavailableReason == nil else {
            store.errorMessage = action.unavailableReason
            return true
        }
        text = ""
        isFocused = false
        action.run()
        return true
    }

    private func restore(_ message: OpenCodeMessageEnvelope) {
        dictation.cancel()
        if let command = store.shellCommand(restoring: message) {
            text = command
            attachments = []
            remoteReferences = []
            isShellMode = true
            isFocused = true
            return
        }
        isShellMode = false
        text = message.parts.filter(\.isAuthoredText).compactMap(\.text).joined(separator: "\n\n")
        attachments = message.parts.compactMap { part in
            guard part.type == "file", let url = part.url, url.hasPrefix("data:"),
                  let comma = url.firstIndex(of: ","), url[..<comma].hasSuffix(";base64"),
                  let data = Data(base64Encoded: String(url[url.index(after: comma)...])) else { return nil }
            return OpenCodePromptAttachment(filename: part.filename ?? String(localized: "Attachment"),
                                            mimeType: part.mime ?? "application/octet-stream", data: data)
        }
        remoteReferences = OpenCodePromptFileReference.restored(from: message, serverID: store.serverID,
            projectID: store.session.projectID, directory: store.directory, workspaceID: store.session.workspaceID)
        if let providerID = message.info.providerID, let modelID = message.info.modelID,
           let model = store.providerModels.flatMap(\.models).first(where: { $0.providerID == providerID && $0.modelID == modelID }) {
            store.selectModel(model)
            store.selectVariant(message.info.variant)
        }
        if let agent = message.info.agent { store.selectAgent(agent) }
        isFocused = true
    }

    private func importPhotos(_ items: [PhotosPickerItem]) {
        isImportingAttachment = true
        Task { @MainActor in
            defer {
                selectedPhotos = []
                isImportingAttachment = false
            }
            do {
                var imported: [OpenCodePromptAttachment] = []
                for (index, item) in items.enumerated() {
                    guard let data = try await item.loadTransferable(type: Data.self) else {
                        throw OpenCodeAttachmentImportError.unreadable(String(localized: "Photo \(index + 1)"))
                    }
                    let type = item.supportedContentTypes.first(where: {
                        $0.preferredMIMEType != nil
                    }) ?? .jpeg
                    let fileExtension = type.preferredFilenameExtension ?? "jpg"
                    imported.append(
                        OpenCodePromptAttachment(
                            filename: String(localized: "Photo \(attachments.count + imported.count + 1).\(fileExtension)"),
                            mimeType: type.preferredMIMEType ?? "image/jpeg",
                            data: data
                        )
                    )
                    try OpenCodePromptAttachment.validate(attachments + imported)
                }
                try appendAttachments(imported)
            } catch {
                attachmentErrorMessage = error.localizedDescription
            }
        }
    }

    private func importFiles(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            attachmentErrorMessage = error.localizedDescription
        case .success(let urls):
            isImportingAttachment = true
            Task { @MainActor in
                defer { isImportingAttachment = false }
                do {
                    guard urls.count + attachments.count <= OpenCodePromptAttachment.maximumCount else {
                        throw OpenCodePromptAttachmentError.tooMany(maximum: OpenCodePromptAttachment.maximumCount)
                    }
                    var imported: [OpenCodePromptAttachment] = []
                    for url in urls {
                        imported.append(try await Self.loadAttachment(from: url))
                        try OpenCodePromptAttachment.validate(attachments + imported)
                    }
                    try appendAttachments(imported)
                } catch {
                    attachmentErrorMessage = error.localizedDescription
                }
            }
        }
    }

    private func appendAttachments(_ imported: [OpenCodePromptAttachment]) throws {
        let updated = attachments + imported
        try OpenCodePromptAttachment.validate(updated)
        attachments = updated
    }

    private static func loadAttachment(from url: URL) async throws -> OpenCodePromptAttachment {
        try await Task.detached(priority: .userInitiated) {
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer {
                if hasAccess { url.stopAccessingSecurityScopedResource() }
            }
            let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values.isRegularFile == true else {
                throw OpenCodeAttachmentImportError.unreadable(url.lastPathComponent)
            }
            if let size = values.fileSize,
               size > OpenCodePromptAttachment.maximumFileBytes {
                throw OpenCodePromptAttachmentError.fileTooLarge(
                    filename: url.lastPathComponent,
                    maximumBytes: OpenCodePromptAttachment.maximumFileBytes
                )
            }
            let type = UTType(filenameExtension: url.pathExtension)
            return OpenCodePromptAttachment(
                filename: url.lastPathComponent,
                mimeType: type?.preferredMIMEType ?? "application/octet-stream",
                data: try Data(contentsOf: url)
            )
        }.value
    }
}

/// How much the control row's knobs spell out. The row shows the first of
/// these that fits beside the microphone and send.
enum OpenCodeComposerKnobDensity: CaseIterable, Sendable {
    case names, compact, icons

    var showsModelName: Bool { self != .icons }
    var showsAgentName: Bool { self == .names }
    var showsVariantName: Bool { self == .names }
}

private extension View {
    /// A knob's label in the control row: its name and glyph, or the glyph
    /// alone in the 44 pt slot the row's other icon buttons use.
    @ViewBuilder
    func composerKnob(showsName: Bool) -> some View {
        if showsName {
            font(.cleanCaptionBold).padding(.horizontal, 8).frame(minHeight: 44).contentShape(Rectangle())
        } else {
            labelStyle(.iconOnly).font(.cleanControlIcon).frame(width: 44, height: 44).contentShape(Rectangle())
        }
    }
}

private enum OpenCodeAttachmentImportError: LocalizedError {
    case unreadable(String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let filename):
            String(localized: "\(filename) couldn’t be read as a file.")
        }
    }
}
