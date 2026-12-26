import SwiftUI
import VoxtBridge
import VoxtDesign
import VoxtIME
#if os(iOS)
import UIKit
#endif

/// Minimalist 26-key typing surface for `VoxtKeyboard`, built on `VoxtDesign` tokens.
/// Adapts seamlessly to both iPhone (248 pt) and iPad (284 pt) extension heights.
struct TypingKeyboardView: View {
    @ObservedObject var typing: TypingController
    let language: String
    let showsNextKeyboard: Bool
    let nextKeyboard: () -> Void
    let returnKeyTitle: String?
    let returnKeyProminent: Bool
    #if os(iOS)
    let makeNextKeyboardButton: (() -> UIButton)?
    #endif
    let switchToVoice: () -> Void

    @Environment(\.voxtTheme) private var theme

    private static let letterRows: [[String]] = [
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l"],
        ["z", "x", "c", "v", "b", "n", "m"],
    ]

    private static let xiaoheHints: [String: String] = [
        "q": "iu", "w": "ei", "e": "e", "r": "uan", "t": "ue", "y": "un", "u": "sh", "i": "ch", "o": "uo", "p": "ie",
        "a": "a", "s": "ong", "d": "ai", "f": "en", "g": "eng", "h": "ang", "j": "an", "k": "ing", "l": "iang",
        "z": "ou", "x": "ia", "c": "ao", "v": "zh", "b": "in", "n": "iao", "m": "ian",
    ]

    private static let numberRowsCN: [[String]] = [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
        ["-", "/", "：", "；", "（", "）", "¥", "@", "“", "”"],
        ["。", "，", "、", "？", "！", "…", "—"],
    ]

    private static let numberRowsEN: [[String]] = [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
        ["-", "/", ":", ";", "(", ")", "$", "&", "@", "\""],
        [".", ",", "?", "!", "'", "_", "~"],
    ]

    private static let symbolRowsCN: [[String]] = [
        ["【", "】", "｛", "｝", "#", "%", "^", "*", "+", "="],
        ["_", "\\", "|", "~", "《", "》", "€", "£", "\u{2022}", "\u{00B7}"],
        ["。", "，", "、", "？", "！", "‘", "’"],
    ]

    private static let symbolRowsEN: [[String]] = [
        ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="],
        ["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "\u{2022}"],
        [".", ",", "?", "!", "'", "`", "\""],
    ]

    var body: some View {
        VStack(spacing: 4) {
            candidateHeader
                .frame(height: 36)
            if typing.expandedCandidates && typing.isComposing {
                expandedCandidateGrid
                    .frame(maxHeight: .infinity)
            } else {
                keyArea
                    .frame(maxHeight: .infinity)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
        .padding(.bottom, 5)
        .frame(maxWidth: 600, maxHeight: .infinity)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Candidate & Toolbar Header

    private var candidateHeader: some View {
        HStack(spacing: 6) {
            if typing.isComposing {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: typing.preedit)
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.colors.textSecondary.color)
                        .lineLimit(1)
                        .padding(.leading, 6)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 2) {
                            ForEach(Array(typing.candidates.enumerated()), id: \.offset) { idx, cand in
                                Button {
                                    VoxtHaptics.selection()
                                    typing.selectCandidate(cand)
                                } label: {
                                    Text(verbatim: cand.text)
                                        .font(.system(size: 16.5, weight: idx == 0 ? .semibold : .regular))
                                        .foregroundStyle(idx == 0 ? theme.colors.textPrimary.color : theme.colors.textPrimary.color.opacity(0.86))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 1.5)
                                        .background(
                                            idx == 0
                                                ? RoundedRectangle(cornerRadius: 7, style: .continuous).fill(pillFill)
                                                : nil
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    VoxtHaptics.selection()
                    typing.toggleExpandedCandidates()
                } label: {
                    Image(systemName: typing.expandedCandidates ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(theme.colors.textSecondary.color)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(pillFill))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(K("More candidates"))
            } else {
                if !typing.associations.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 4) {
                            ForEach(typing.associations, id: \.self) { word in
                                Button {
                                    VoxtHaptics.selection()
                                    typing.selectAssociation(word)
                                } label: {
                                    Text(verbatim: word)
                                        .font(.system(size: 15.5, weight: .regular))
                                        .foregroundStyle(theme.colors.textPrimary.color)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 3.5)
                                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(pillFill))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(spacing: 6) {
                        Text("Voxt")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(theme.colors.textSecondary.color)
                        if typing.inputLanguage == .chinese {
                            schemeToggleButton
                        }
                    }
                    .padding(.leading, 6)
                    Spacer(minLength: 4)
                }

                if typing.inputLanguage == .chinese && !typing.associations.isEmpty {
                    schemeToggleButton
                }

                Button {
                    VoxtHaptics.selection()
                    typing.commitPendingForModeSwitch()
                    switchToVoice()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "waveform")
                            .font(.system(size: 12, weight: .semibold))
                        Text(K("Voice"))
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(theme.colors.textPrimary.color)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4.5)
                    .background(Capsule().fill(pillFill))
                }
                .buttonStyle(TypingKeyTapStyle())
                .accessibilityLabel(K("Voice mode"))
            }
        }
        .padding(.horizontal, 4)
    }

    private var schemeToggleButton: some View {
        Button {
            VoxtHaptics.selection()
            typing.toggleChineseScheme()
        } label: {
            Text(typing.chineseScheme == .xiaohe ? K("Xiaohe") : K("Pinyin"))
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(theme.colors.textPrimary.color)
                .padding(.horizontal, 8.5)
                .padding(.vertical, 3.5)
                .background(Capsule().fill(pillFill))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Expanded Candidate Grid

    private var expandedCandidateGrid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 5)], spacing: 5) {
                ForEach(Array(typing.candidates.enumerated()), id: \.offset) { idx, cand in
                    Button {
                        VoxtHaptics.selection()
                        typing.selectCandidate(cand)
                    } label: {
                        Text(verbatim: cand.text)
                            .font(.system(size: 16.5, weight: idx == 0 ? .semibold : .regular))
                            .foregroundStyle(theme.colors.textPrimary.color)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .padding(.horizontal, 6)
                            .background(TypingKeySurface(prominent: true, isDark: theme.isDark))
                    }
                    .buttonStyle(TypingKeyTapStyle())
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
        }
    }

    // MARK: - 4-Row Key Grid (adapts smoothly to 248 pt iPhone / 284 pt iPad)

    private var keyArea: some View {
        VStack(spacing: 5) {
            switch typing.layer {
            case .letters:
                letterRowsView
            case .numbers:
                symbolRowsView(typing.inputLanguage == .chinese ? Self.numberRowsCN : Self.numberRowsEN, isSymbols: false)
            case .symbols:
                symbolRowsView(typing.inputLanguage == .chinese ? Self.symbolRowsCN : Self.symbolRowsEN, isSymbols: true)
            }
            bottomRow
                .frame(maxHeight: .infinity)
        }
    }

    private var letterRowsView: some View {
        let showHints = typing.inputLanguage == .chinese && typing.chineseScheme == .xiaohe && typing.showXiaoheHints
        let uppercase = typing.inputLanguage == .english && typing.shift != .off
        return Group {
            // Row 1: q..p
            HStack(spacing: 4) {
                ForEach(Self.letterRows[0], id: \.self) { key in
                    TypingLetterKey(
                        label: uppercase ? key.uppercased() : key,
                        hint: showHints ? Self.xiaoheHints[key] : nil,
                        isDark: theme.isDark
                    ) {
                        typing.tapLetter(key)
                    }
                }
            }
            .frame(maxHeight: .infinity)

            // Row 2: a..l
            HStack(spacing: 4) {
                ForEach(Self.letterRows[1], id: \.self) { key in
                    TypingLetterKey(
                        label: uppercase ? key.uppercased() : key,
                        hint: showHints ? Self.xiaoheHints[key] : nil,
                        isDark: theme.isDark
                    ) {
                        typing.tapLetter(key)
                    }
                }
            }
            .padding(.horizontal, 16)
            .frame(maxHeight: .infinity)

            // Row 3: shift/delimiter + z..m + backspace
            HStack(spacing: 4) {
                TypingSpecialKey(isDark: theme.isDark, active: typing.shift != .off && typing.inputLanguage == .english) {
                    typing.tapShift()
                } label: {
                    if typing.inputLanguage == .chinese && typing.isComposing {
                        Text(verbatim: "'")
                            .font(.system(size: 18, weight: .semibold, design: .rounded))
                    } else {
                        Image(systemName: shiftSymbolName)
                            .font(.system(size: 15.5, weight: .medium))
                    }
                }
                .frame(width: 42)
                .accessibilityLabel(K("Shift"))

                ForEach(Self.letterRows[2], id: \.self) { key in
                    TypingLetterKey(
                        label: uppercase ? key.uppercased() : key,
                        hint: showHints ? Self.xiaoheHints[key] : nil,
                        isDark: theme.isDark
                    ) {
                        typing.tapLetter(key)
                    }
                }

                TypingBackspaceKey(isDark: theme.isDark, action: { typing.tapBackspace() })
                    .frame(width: 44)
                    .accessibilityLabel(K("Delete"))
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func symbolRowsView(_ rows: [[String]], isSymbols: Bool) -> some View {
        Group {
            HStack(spacing: 4) {
                ForEach(rows[0], id: \.self) { sym in
                    TypingLetterKey(label: sym, hint: nil, isDark: theme.isDark) {
                        typing.tapSymbol(sym)
                    }
                }
            }
            .frame(maxHeight: .infinity)

            HStack(spacing: 4) {
                ForEach(rows[1], id: \.self) { sym in
                    TypingLetterKey(label: sym, hint: nil, isDark: theme.isDark) {
                        typing.tapSymbol(sym)
                    }
                }
            }
            .frame(maxHeight: .infinity)

            HStack(spacing: 4) {
                TypingSpecialKey(isDark: theme.isDark, active: false) {
                    typing.setLayer(isSymbols ? .numbers : .symbols)
                } label: {
                    Text(verbatim: isSymbols ? "123" : "#+=")
                        .font(.system(size: 13.5, weight: .medium))
                }
                .frame(width: 46)

                ForEach(rows[2], id: \.self) { sym in
                    TypingLetterKey(label: sym, hint: nil, isDark: theme.isDark) {
                        typing.tapSymbol(sym)
                    }
                }

                TypingBackspaceKey(isDark: theme.isDark, action: { typing.tapBackspace() })
                    .frame(width: 46)
                    .accessibilityLabel(K("Delete"))
            }
            .frame(maxHeight: .infinity)
        }
    }

    private var bottomRow: some View {
        let isCN = typing.inputLanguage == .chinese
        let isLetters = typing.layer == .letters
        let effectiveReturnLabel = typing.isComposing ? K("Confirm") : (returnKeyTitle ?? K("Return"))
        let highlightReturn = typing.isComposing || returnKeyProminent
        return HStack(spacing: 4) {
            TypingSpecialKey(isDark: theme.isDark, active: false) {
                typing.setLayer(isLetters ? .numbers : .letters)
            } label: {
                Text(verbatim: isLetters ? "123" : "ABC")
                    .font(.system(size: 13.5, weight: .medium))
            }
            .frame(width: 44)

            TypingSpecialKey(isDark: theme.isDark, active: false) {
                typing.toggleInputLanguage()
            } label: {
                Text(verbatim: isCN ? "中/En" : "En/中")
                    .font(.system(size: 12, weight: .medium))
            }
            .frame(width: 44)

            if showsNextKeyboard {
                #if os(iOS)
                if let makeNextKeyboardButton {
                    TypingNativeGlobeKey(
                        isDark: theme.isDark,
                        accessibilityLabel: K("Next keyboard"),
                        makeButton: makeNextKeyboardButton
                    )
                    .frame(width: 38)
                } else {
                    TypingSpecialKey(isDark: theme.isDark, active: false, action: nextKeyboard) {
                        Image(systemName: "globe")
                            .font(.system(size: 15.5, weight: .medium))
                    }
                    .frame(width: 38)
                    .accessibilityLabel(K("Next keyboard"))
                }
                #else
                TypingSpecialKey(isDark: theme.isDark, active: false, action: nextKeyboard) {
                    Image(systemName: "globe")
                        .font(.system(size: 15.5, weight: .medium))
                }
                .frame(width: 38)
                .accessibilityLabel(K("Next keyboard"))
                #endif
            }

            if isCN && isLetters {
                TypingLetterKey(label: "，", hint: nil, isDark: theme.isDark) {
                    typing.tapSymbol("，")
                }
                .frame(width: 30)
            }

            Button {
                playKeyFeedback()
                typing.tapSpace()
            } label: {
                Text(spaceTitle)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(theme.colors.textPrimary.color)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(TypingKeySurface(prominent: true, isDark: theme.isDark))
            }
            .buttonStyle(TypingKeyTapStyle())

            if isCN && isLetters {
                TypingLetterKey(label: "。", hint: nil, isDark: theme.isDark) {
                    typing.tapSymbol("。")
                }
                .frame(width: 30)
            }

            TypingSpecialKey(isDark: theme.isDark, active: highlightReturn) {
                typing.tapReturn()
            } label: {
                Text(verbatim: effectiveReturnLabel)
                    .font(.system(size: 13.5, weight: highlightReturn ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(width: 62)
        }
    }

    private var spaceTitle: String {
        if typing.inputLanguage == .english {
            return K("space")
        }
        return typing.chineseScheme == .xiaohe ? K("Xiaohe") : K("Pinyin")
    }

    private var shiftSymbolName: String {
        switch typing.shift {
        case .off: return "shift"
        case .once: return "shift.fill"
        case .capsLock: return "capslock.fill"
        }
    }

    private var pillFill: Color {
        theme.isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.065)
    }

    private func K(_ key: String) -> String {
        KeyboardView.localized(key, language: language)
    }
}

@MainActor
private func playKeyFeedback() {
    #if os(iOS)
    UIDevice.current.playInputClick()
    #endif
    VoxtHaptics.lightImpact()
}

private struct TypingLetterKey: View {
    let label: String
    let hint: String?
    let isDark: Bool
    let action: () -> Void

    var body: some View {
        Button {
            playKeyFeedback()
            action()
        } label: {
            ZStack {
                TypingKeySurface(prominent: true, isDark: isDark)
                if let hint, !hint.isEmpty {
                    VStack(spacing: 0) {
                        Text(verbatim: hint)
                            .font(.system(size: 8, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.secondary.opacity(0.82))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Text(verbatim: label)
                            .font(.system(size: 18, weight: .regular))
                            .foregroundStyle(Color.primary)
                            .offset(y: -1)
                    }
                    .padding(.vertical, 1)
                } else {
                    Text(verbatim: label)
                        .font(.system(size: 19, weight: .regular))
                        .foregroundStyle(Color.primary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(TypingKeyTapStyle())
    }
}

private struct TypingSpecialKey<Label: View>: View {
    let isDark: Bool
    let active: Bool
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button {
            playKeyFeedback()
            action()
        } label: {
            label()
                .foregroundStyle(active ? (isDark ? Color.black : Color.white) : Color.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(TypingKeySurface(prominent: false, isDark: isDark, highlighted: active))
        }
        .buttonStyle(TypingKeyTapStyle())
    }
}

private struct TypingBackspaceKey: View {
    let isDark: Bool
    let action: () -> Void

    @State private var repeating: Task<Void, Never>?
    @GestureState private var pressing = false

    var body: some View {
        let pressed = repeating != nil
        Image(systemName: "delete.left")
            .font(.system(size: 15.5, weight: .medium))
            .foregroundStyle(Color.primary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(TypingKeySurface(prominent: false, isDark: isDark, highlighted: false, pressed: pressed))
            .scaleEffect(pressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($pressing) { _, state, _ in
                        state = true
                    }
                    .onChanged { _ in
                        guard repeating == nil else { return }
                        playKeyFeedback()
                        action()
                        repeating = Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(420))
                            while !Task.isCancelled {
                                action()
                                try? await Task.sleep(for: .milliseconds(80))
                            }
                        }
                    }
                    .onEnded { _ in
                        stopRepeating()
                    }
            )
            .onChange(of: pressing) { _, active in
                if !active { stopRepeating() }
            }
            .onDisappear { stopRepeating() }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }

    private func stopRepeating() {
        repeating?.cancel()
        repeating = nil
    }
}

#if os(iOS)
private struct TypingNativeGlobeKey: View {
    let isDark: Bool
    let accessibilityLabel: String
    let makeButton: () -> UIButton

    var body: some View {
        ZStack {
            TypingKeySurface(prominent: false, isDark: isDark)
            Image(systemName: "globe")
                .font(.system(size: 15.5, weight: .medium))
                .foregroundStyle(Color.primary)
                .allowsHitTesting(false)
            TypingGlobeButtonOverlay(makeButton: makeButton)
        }
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isButton)
    }
}

private struct TypingGlobeButtonOverlay: UIViewRepresentable {
    let makeButton: () -> UIButton

    func makeUIView(context: Context) -> UIButton {
        let button = makeButton()
        button.backgroundColor = .clear
        button.setTitle(nil, for: .normal)
        button.setImage(nil, for: .normal)
        return button
    }

    func updateUIView(_ uiView: UIButton, context: Context) {}
}
#endif

private struct TypingKeySurface: View {
    let prominent: Bool
    let isDark: Bool
    var highlighted: Bool = false
    var pressed: Bool = false

    var body: some View {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(fill)
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06), lineWidth: 0.5)
            )
            .shadow(
                color: .black.opacity(prominent ? (isDark ? 0.30 : 0.14) : 0.06),
                radius: 0.6,
                x: 0,
                y: 1
            )
    }

    private var fill: Color {
        if highlighted {
            return isDark ? Color.white.opacity(0.88) : Color(white: 0.15)
        }
        switch (isDark, prominent, pressed) {
        case (true, true, false): return Color.white.opacity(0.20)
        case (true, true, true): return Color.white.opacity(0.30)
        case (true, false, false): return Color.white.opacity(0.10)
        case (true, false, true): return Color.white.opacity(0.20)
        case (false, true, false): return Color.white.opacity(0.96)
        case (false, true, true): return Color.white.opacity(0.75)
        case (false, false, false): return Color.black.opacity(0.08)
        case (false, false, true): return Color.black.opacity(0.16)
        }
    }
}

private struct TypingKeyTapStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.78 : 1)
            .animation(.easeOut(duration: 0.06), value: configuration.isPressed)
    }
}
