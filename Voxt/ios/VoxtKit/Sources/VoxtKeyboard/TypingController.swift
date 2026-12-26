import Foundation
import VoxtBridge
import VoxtIME

/// Stateful controller for the minimalist offline 26-key typing layer in `VoxtKeyboard`.
/// Lazily loads the `mmap` Chinese lexicon only when typing mode is used, and releases
/// idle resources on iOS memory warnings to stay well within the 60 MB extension ceiling.
@MainActor
public final class TypingController: ObservableObject {
    public enum InputLanguage: String, Equatable, Sendable {
        case chinese
        case english
    }

    public enum KeyboardLayer: Equatable, Sendable {
        case letters
        case numbers
        case symbols
    }

    public enum ShiftState: Equatable, Sendable {
        case off
        case once
        case capsLock
    }

    @Published public var inputLanguage: InputLanguage = .chinese
    @Published public var chineseScheme: ChineseInputScheme = .xiaohe
    @Published public var showXiaoheHints: Bool = true
    @Published public var layer: KeyboardLayer = .letters
    @Published public var shift: ShiftState = .off

    @Published public private(set) var preedit: String = ""
    @Published public private(set) var candidates: [IMECandidate] = []
    @Published public private(set) var associations: [String] = []
    @Published public var expandedCandidates: Bool = false

    private let input: TextInput
    private let userFrequencyURL: URL?
    private let providedLexicon: BinaryLexicon?
    private var engine: ChineseIMEEngine?
    private var lastShiftTap: Date?

    public var isComposing: Bool {
        !(engine?.isEmpty ?? true)
    }

    public init(
        input: TextInput,
        userFrequencyURL: URL? = nil,
        lexicon: BinaryLexicon? = nil,
        preference: KeyboardTypingPreference = KeyboardTypingPreference()
    ) {
        self.input = input
        self.userFrequencyURL = userFrequencyURL
        self.providedLexicon = lexicon
        apply(preference: preference)
    }

    public func apply(preference: KeyboardTypingPreference) {
        let mapped: ChineseInputScheme = preference.chineseScheme == .pinyin ? .pinyin : .xiaohe
        if chineseScheme != mapped {
            chineseScheme = mapped
            engine?.scheme = mapped
            syncComposingState()
        }
        if showXiaoheHints != preference.showXiaoheHints {
            showXiaoheHints = preference.showXiaoheHints
        }
    }

    /// Toggles between Xiaohe Shuangpin and Full Pinyin directly from the keyboard bar.
    public func toggleChineseScheme() {
        let next: ChineseInputScheme = chineseScheme == .xiaohe ? .pinyin : .xiaohe
        chineseScheme = next
        engine?.scheme = next
        syncComposingState()
    }

    /// Toggles between Chinese and English typing; commits any active composition first.
    public func toggleInputLanguage() {
        commitPendingRawOrBest(preferRaw: false)
        inputLanguage = (inputLanguage == .chinese) ? .english : .chinese
        layer = .letters
        shift = .off
        associations = []
        expandedCandidates = false
    }

    public func setLayer(_ newLayer: KeyboardLayer) {
        if newLayer != .letters {
            commitPendingRawOrBest(preferRaw: false)
        }
        layer = newLayer
        expandedCandidates = false
    }

    public func tapShift() {
        if inputLanguage == .chinese && isComposing {
            if let eng = ensureEngine(), eng.type("'") {
                syncComposingState()
            }
            return
        }
        let now = Date()
        switch shift {
        case .off:
            shift = .once
        case .once:
            if let last = lastShiftTap, now.timeIntervalSince(last) < 0.35 {
                shift = .capsLock
            } else {
                shift = .off
            }
        case .capsLock:
            shift = .off
        }
        lastShiftTap = now
    }

    /// Handles a lowercase ASCII letter key tap (`a`-`z`).
    public func tapLetter(_ lower: String) {
        guard let ch = lower.first else { return }
        if inputLanguage == .chinese && layer == .letters {
            if let eng = ensureEngine(), eng.type(ch) {
                associations = []
                syncComposingState()
                return
            }
        }
        let text = (shift == .off) ? lower : lower.uppercased()
        input.insertText(text)
        if shift == .once {
            shift = .off
        }
        associations = []
    }

    /// Handles a direct symbol, digit, or punctuation key tap.
    public func tapSymbol(_ text: String) {
        commitPendingRawOrBest(preferRaw: false)
        input.insertText(text)
        associations = []
        if layer != .letters && text == " " {
            layer = .letters
        }
    }

    /// Handles Space bar: commits top candidate while composing, otherwise inserts a space.
    public func tapSpace() {
        if let eng = engine, !eng.isEmpty {
            let committed = eng.commitBest()
            if !committed.isEmpty {
                input.insertText(committed)
                refreshAssociations(after: committed)
            }
            syncComposingState()
            return
        }
        input.insertText(" ")
        associations = []
        if layer != .letters {
            layer = .letters
        }
    }

    /// Handles Return key: commits raw letters while composing (standard iOS Chinese IME behavior),
    /// otherwise inserts a newline.
    public func tapReturn() {
        if let eng = engine, !eng.isEmpty {
            let raw = eng.commitRaw()
            if !raw.isEmpty {
                input.insertText(raw)
            }
            associations = []
            syncComposingState()
            return
        }
        input.insertText("\n")
        associations = []
    }

    /// Handles Backspace: deletes from composing buffer first, otherwise deletes from text field.
    public func tapBackspace() {
        if let eng = engine, !eng.isEmpty {
            _ = eng.deleteBackward()
            syncComposingState()
            return
        }
        associations = []
        input.deleteBackward()
    }

    /// Selects a candidate from the candidate strip or expanded grid.
    public func selectCandidate(_ candidate: IMECandidate) {
        guard let eng = engine else { return }
        let committed = eng.select(candidate)
        if !committed.isEmpty {
            input.insertText(committed)
            if eng.isEmpty {
                refreshAssociations(after: committed)
            }
        }
        syncComposingState()
    }

    /// Inserts a next-word association suggestion.
    public func selectAssociation(_ text: String) {
        guard !text.isEmpty else { return }
        input.insertText(text)
        refreshAssociations(after: text)
    }

    /// Clears any active composition when focus moves to another text field or keyboard disappears.
    public func resetComposing() {
        engine?.clear()
        associations = []
        syncComposingState()
    }

    /// Commits any pending composing buffer before switching back to Voice mode.
    public func commitPendingForModeSwitch() {
        commitPendingRawOrBest(preferRaw: false)
    }

    /// Releases idle IME memory when iOS signals memory pressure.
    public func handleMemoryWarning() {
        if !isComposing {
            engine?.userFrequency.flush()
            engine = nil
            associations = []
        }
    }

    // MARK: - Helpers

    private func ensureEngine() -> ChineseIMEEngine? {
        if let engine { return engine }
        guard let lexicon = providedLexicon ?? BinaryLexicon.bundled() else { return nil }
        let userStore = UserFrequencyStore(url: userFrequencyURL)
        let created = ChineseIMEEngine(lexicon: lexicon, scheme: chineseScheme, userFrequency: userStore)
        engine = created
        return created
    }

    private func commitPendingRawOrBest(preferRaw: Bool) {
        guard let eng = engine, !eng.isEmpty else { return }
        let text = preferRaw ? eng.commitRaw() : eng.commitBest()
        if !text.isEmpty {
            input.insertText(text)
        }
        syncComposingState()
    }

    private func syncComposingState() {
        guard let eng = engine, !eng.isEmpty else {
            preedit = ""
            candidates = []
            expandedCandidates = false
            return
        }
        preedit = eng.preedit
        candidates = eng.candidates(limit: expandedCandidates ? 60 : 24)
    }

    public func toggleExpandedCandidates() {
        guard isComposing else {
            expandedCandidates = false
            return
        }
        expandedCandidates.toggle()
        if let eng = engine {
            candidates = eng.candidates(limit: expandedCandidates ? 60 : 24)
        }
    }

    private func refreshAssociations(after text: String) {
        guard inputLanguage == .chinese, let eng = engine else {
            associations = []
            return
        }
        associations = eng.associations(after: text, limit: 10)
    }
}
