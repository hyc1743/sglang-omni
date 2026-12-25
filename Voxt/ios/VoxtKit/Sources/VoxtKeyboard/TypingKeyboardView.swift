import SwiftUI
import VoxtBridge
import VoxtIME

/// Minimalist 26-key typing surface for `VoxtKeyboard`, sharing Voxt's monochrome visual language.
/// Fits inside the same 270pt height budget as the Voice screen so mode transitions never jump.
struct TypingKeyboardView: View {
    @ObservedObject var typing: TypingController
    let language: String
    let showsNextKeyboard: Bool
    let nextKeyboard: () -> Void
    let switchToVoice: () -> Void
    @Environment(\.colorScheme) private var scheme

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
        ["_", "\\", "|", "~", "《", "》", "€", "£", "•", "·"],
        ["。", "，", "、", "？", "！", "‘", "’"],
    ]

    private static let symbolRowsEN: [[String]] = [
        ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="],
        ["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"],
        [".", ",", "?", "!", "'", "`", "\""],
    ]

    var body: some View {
        VStack(spacing: 5) {
            candidateHeader
                .frame(height: 38)
            if typing.expandedCandidates && typing.isComposing {
                expandedCandidateGrid
                    .frame(maxHeight: .infinity)
            } else {
                keyArea
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Top Candidate & Toolbar Strip

    private var candidateHeader: some View {
        HStack(spacing: 6) {
            if typing.isComposing {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: typing.preedit)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                        .padding(.leading, 6)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 2) {
                            ForEach(Array(typing.candidates.enumerated()), id: \.offset) { idx, cand in
                                Button {
                                    Haptics.select()
                                    typing.selectCandidate(cand)
                                } label: {
                                    Text(verbatim: cand.text)
                                        .font(.system(size: 17, weight: idx == 0 ? .semibold : .regular))
                                        .foregroundStyle(idx == 0 ? Color.primary : Color.primary.opacity(0.86))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 2)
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
                    Haptics.select()
                    typing.toggleExpandedCandidates()
                } label: {
                    Image(systemName: typing.expandedCandidates ? "chevron.up" : "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.secondary)
                        .frame(width: 30, height: 30)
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
                                    Haptics.select()
                                    typing.selectAssociation(word)
                                } label: {
                                    Text(verbatim: word)
                                        .font(.system(size: 16, weight: .regular))
                                        .foregroundStyle(Color.primary)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous).fill(pillFill)
                                        )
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
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.secondary)
                        if typing.inputLanguage == .chinese {
                            Button {
                                Haptics.select()
                                typing.toggleChineseScheme()
                            } label: {
                                Text(typing.chineseScheme == .xiaohe ? K("Xiaohe") : K("Pinyin"))
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Color.primary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3.5)
                                    .background(Capsule().fill(pillFill))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.leading, 6)
                    Spacer(minLength: 4)
                }

                // Quick scheme toggle stays reachable even when associations show
                if typing.inputLanguage == .chinese && !typing.associations.isEmpty {
                    Button {
                        Haptics.select()
                        typing.toggleChineseScheme()
                    } label: {
                        Text(typing.chineseScheme == .xiaohe ? K("Xiaohe") : K("Pinyin"))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Color.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(pillFill))
                    }
                    .buttonStyle(.plain)
                }

                // One-tap switch back to Voxt voice orb
                Button {
                    Haptics.select()
                    typing.commitPendingForModeSwitch()
                    switchToVoice()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "waveform")
                            .font(.system(size: 12.5, weight: .semibold))
                        Text(K("Voice"))
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(pillFill))
                }
                .buttonStyle(TactilePressStyle())
                .accessibilityLabel(K("Voice mode"))
            }
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Expanded Candidate Grid

    private var expandedCandidateGrid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 54), spacing: 6)], spacing: 6) {
                ForEach(Array(typing.candidates.enumerated()), id: \.offset) { idx, cand in
                    Button {
                        Haptics.select()
                        typing.selectCandidate(cand)
                    } label: {
                        Text(verbatim: cand.text)
                            .font(.system(size: 17, weight: idx == 0 ? .semibold : .regular))
                            .foregroundStyle(Color.primary)
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .padding(.horizontal, 6)
                            .background(KeySurface(prominent: true, scheme: scheme))
                    }
                    .buttonStyle(TactilePressStyle())
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
        }
    }

    // MARK: - 4-Row Key Area

    private var keyArea: some View {
        VStack(spacing: 6) {
            switch typing.layer {
            case .letters:
                letterRowsView
            case .numbers:
                symbolRowsView(typing.inputLanguage == .chinese ? Self.numberRowsCN : Self.numberRowsEN, isSymbols: false)
            case .symbols:
                symbolRowsView(typing.inputLanguage == .chinese ? Self.symbolRowsCN : Self.symbolRowsEN, isSymbols: true)
            }
            bottomRow
                .frame(height: 44)
        }
    }

    private var letterRowsView: some View {
        let showHints = typing.inputLanguage == .chinese && typing.chineseScheme == .xiaohe && typing.showXiaoheHints
        let uppercase = typing.inputLanguage == .english && typing.shift != .off
        return VStack(spacing: 6) {
            // Row 1: q..p
            HStack(spacing: 4) {
                ForEach(Self.letterRows[0], id: \.self) { key in
                    LetterKeyButton(
                        label: uppercase ? key.uppercased() : key,
                        hint: showHints ? Self.xiaoheHints[key] : nil,
                        scheme: scheme
                    ) {
                        typing.tapLetter(key)
                    }
                }
            }
            .frame(height: 46)

            // Row 2: a..l (standard centered half-key inset)
            HStack(spacing: 4) {
                ForEach(Self.letterRows[1], id: \.self) { key in
                    LetterKeyButton(
                        label: uppercase ? key.uppercased() : key,
                        hint: showHints ? Self.xiaoheHints[key] : nil,
                        scheme: scheme
                    ) {
                        typing.tapLetter(key)
                    }
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 46)

            // Row 3: shift/delimiter + z..m + delete
            HStack(spacing: 4) {
                SpecialKeyButton(scheme: scheme, active: typing.shift != .off && typing.inputLanguage == .english) {
                    typing.tapShift()
                } label: {
                    if typing.inputLanguage == .chinese && typing.isComposing {
                        Text(verbatim: "'")
                            .font(.system(size: 18, weight: .semibold, design: .rounded))
                    } else {
                        Image(systemName: shiftSymbolName)
                            .font(.system(size: 16, weight: .medium))
                    }
                }
                .frame(width: 42)
                .accessibilityLabel(K("Shift"))

                ForEach(Self.letterRows[2], id: \.self) { key in
                    LetterKeyButton(
                        label: uppercase ? key.uppercased() : key,
                        hint: showHints ? Self.xiaoheHints[key] : nil,
                        scheme: scheme
                    ) {
                        typing.tapLetter(key)
                    }
                }

                RepeatingDockKey(scheme: scheme, action: { typing.tapBackspace() }) {
                    Image(systemName: "delete.left")
                        .font(.system(size: 16, weight: .medium))
                }
                .frame(width: 44)
                .accessibilityLabel(K("Delete"))
            }
            .frame(height: 46)
        }
    }

    private func symbolRowsView(_ rows: [[String]], isSymbols: Bool) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                ForEach(rows[0], id: \.self) { sym in
                    LetterKeyButton(label: sym, hint: nil, scheme: scheme) {
                        typing.tapSymbol(sym)
                    }
                }
            }
            .frame(height: 46)

            HStack(spacing: 4) {
                ForEach(rows[1], id: \.self) { sym in
                    LetterKeyButton(label: sym, hint: nil, scheme: scheme) {
                        typing.tapSymbol(sym)
                    }
                }
            }
            .frame(height: 46)

            HStack(spacing: 4) {
                SpecialKeyButton(scheme: scheme, active: false) {
                    typing.setLayer(isSymbols ? .numbers : .symbols)
                } label: {
                    Text(verbatim: isSymbols ? "123" : "#+=")
                        .font(.system(size: 13.5, weight: .medium))
                }
                .frame(width: 46)

                ForEach(rows[2], id: \.self) { sym in
                    LetterKeyButton(label: sym, hint: nil, scheme: scheme) {
                        typing.tapSymbol(sym)
                    }
                }

                RepeatingDockKey(scheme: scheme, action: { typing.tapBackspace() }) {
                    Image(systemName: "delete.left")
                        .font(.system(size: 16, weight: .medium))
                }
                .frame(width: 46)
                .accessibilityLabel(K("Delete"))
            }
            .frame(height: 46)
        }
    }

    private var bottomRow: some View {
        let isCN = typing.inputLanguage == .chinese
        let isLetters = typing.layer == .letters
        return HStack(spacing: 4) {
            // 123 / ABC layer toggle
            SpecialKeyButton(scheme: scheme, active: false) {
                typing.setLayer(isLetters ? .numbers : .letters)
            } label: {
                Text(verbatim: isLetters ? "123" : "ABC")
                    .font(.system(size: 13.5, weight: .medium))
            }
            .frame(width: 44)

            // Chinese / English toggle
            SpecialKeyButton(scheme: scheme, active: false) {
                typing.toggleInputLanguage()
            } label: {
                Text(verbatim: isCN ? "中/En" : "En/中")
                    .font(.system(size: 12.5, weight: .medium))
            }
            .frame(width: 46)

            if showsNextKeyboard {
                SpecialKeyButton(scheme: scheme, active: false, action: nextKeyboard) {
                    Image(systemName: "globe")
                        .font(.system(size: 16, weight: .medium))
                }
                .frame(width: 38)
                .accessibilityLabel(K("Next keyboard"))
            }

            if isCN && isLetters {
                LetterKeyButton(label: "，", hint: nil, scheme: scheme) {
                    typing.tapSymbol("，")
                }
                .frame(width: 32)
            }

            // Spacebar (commits top candidate while composing)
            Button {
                Haptics.key()
                typing.tapSpace()
            } label: {
                Text(spaceTitle)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(KeySurface(prominent: true, scheme: scheme))
            }
            .buttonStyle(TactilePressStyle())

            if isCN && isLetters {
                LetterKeyButton(label: "。", hint: nil, scheme: scheme) {
                    typing.tapSymbol("。")
                }
                .frame(width: 32)
            }

            // Return (commits raw letters while composing, else newline)
            SpecialKeyButton(scheme: scheme, active: typing.isComposing) {
                typing.tapReturn()
            } label: {
                Text(typing.isComposing ? K("Confirm") : K("Return"))
                    .font(.system(size: 14, weight: .medium))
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
        scheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.065)
    }

    private func K(_ key: String) -> String {
        KeyboardView.localized(key, language: language)
    }
}

private struct LetterKeyButton: View {
    let label: String
    let hint: String?
    let scheme: ColorScheme
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.key()
            action()
        } label: {
            ZStack {
                KeySurface(prominent: true, scheme: scheme)
                if let hint, !hint.isEmpty {
                    VStack(spacing: 0) {
                        Text(verbatim: hint)
                            .font(.system(size: 8.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.secondary.opacity(0.8))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Text(verbatim: label)
                            .font(.system(size: 19, weight: .regular))
                            .foregroundStyle(Color.primary)
                            .offset(y: -1)
                    }
                    .padding(.vertical, 2)
                } else {
                    Text(verbatim: label)
                        .font(.system(size: 20, weight: .regular))
                        .foregroundStyle(Color.primary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(KeyTapStyle())
    }
}

private struct SpecialKeyButton<Label: View>: View {
    let scheme: ColorScheme
    let active: Bool
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button {
            Haptics.key()
            action()
        } label: {
            label()
                .foregroundStyle(active ? (scheme == .dark ? Color.black : Color.white) : Color.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(KeySurface(prominent: false, scheme: scheme, highlighted: active))
        }
        .buttonStyle(KeyTapStyle())
    }
}

private struct KeySurface: View {
    let prominent: Bool
    let scheme: ColorScheme
    var highlighted: Bool = false

    var body: some View {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(fill)
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(scheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06), lineWidth: 0.5)
            )
            .shadow(
                color: .black.opacity(prominent ? (scheme == .dark ? 0.30 : 0.14) : 0.06),
                radius: 0.6,
                x: 0,
                y: 1
            )
    }

    private var fill: Color {
        if highlighted {
            return scheme == .dark ? Color.white.opacity(0.88) : Color(white: 0.15)
        }
        switch (scheme, prominent) {
        case (.dark, true): return Color.white.opacity(0.20)
        case (.dark, false): return Color.white.opacity(0.10)
        case (_, true): return Color.white.opacity(0.96)
        case (_, false): return Color.black.opacity(0.08)
        }
    }
}

private struct KeyTapStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.78 : 1)
            .animation(.easeOut(duration: 0.06), value: configuration.isPressed)
    }
}
