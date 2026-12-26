import Foundation
import Testing
import VoxtBridge
import VoxtIME
@testable import VoxtKeyboard

@Suite struct VoxtIMETests {
    private static func makeEngine(scheme: ChineseInputScheme = .xiaohe) throws -> ChineseIMEEngine {
        let lexicon = try #require(BinaryLexicon.bundled(), "voxt-ime-zh.dat must be bundled in VoxtIME")
        return ChineseIMEEngine(lexicon: lexicon, scheme: scheme)
    }

    @Test func bundledLexiconLoadsAndHasExpectedScale() throws {
        let lexicon = try #require(BinaryLexicon.bundled())
        #expect(lexicon.syllables.count >= 400)
        #expect(lexicon.keyCount > 50_000)
        #expect(lexicon.entryCount > 80_000)
        #expect(lexicon.assocKeyCount > 5_000)
    }

    @Test func xiaoheShuangpinDecodesEverydaySentences() throws {
        let engine = try Self.makeEngine(scheme: .xiaohe)
        let cases: [(String, String)] = [
            ("nihc", "你好"),
            ("womfjbtmquiifj", "我们今天去吃饭"),
            ("jbtmtmqivfhc", "今天天气真好"),
            ("bwjkuhhd", "北京上海"),
            ("ulpb", "双拼"),
            ("woxlgwvegexlmutige", "我想给这个项目提个"),
            ("wovgzduhbj", "我正在上班"),
            ("womfyiqiquxtxi", "我们一起去学习"),
            ("qkwfvegejmpjhcysma", "请问这个键盘好用吗"),
            ("yuybuuru", "语音输入"),
            ("uurufaybqk", "输入法引擎"),
            ("rfgsving", "人工智能"),
            ("lvyz", "旅游"),
            ("aihc", "爱好"),
            ("adhc", "爱好"),
            ("ahgv", "昂贵"),
        ]
        for (keys, expected) in cases {
            engine.clear()
            for ch in keys {
                #expect(engine.type(ch))
            }
            #expect(engine.bestConversion == expected, "Xiaohe \(keys) -> \(engine.bestConversion), expected \(expected)")
        }
    }

    @Test func fullPinyinDecodesPhrasesAndAbbreviations() throws {
        let engine = try Self.makeEngine(scheme: .pinyin)
        let cases: [(String, String)] = [
            ("nihao", "你好"),
            ("shuangpin", "双拼"),
            ("zhongguo", "中国"),
            ("jintian", "今天"),
            ("xi'an", "西安"),
        ]
        for (keys, expected) in cases {
            engine.clear()
            for ch in keys {
                #expect(engine.type(ch))
            }
            #expect(engine.bestConversion == expected, "Pinyin \(keys) -> \(engine.bestConversion), expected \(expected)")
        }

        // Initial abbreviation: "zg" should include "中国"
        engine.clear()
        _ = engine.type("z")
        _ = engine.type("g")
        let texts = engine.candidates(limit: 15).map(\.text)
        #expect(texts.contains("中国"), "Abbreviation zg candidates: \(texts)")
    }

    @Test func partialCandidateSelectionAndUserFrequencyLearning() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let freqURL = dir.appendingPathComponent("freq.json")
        let lexicon = try #require(BinaryLexicon.bundled())
        let store = UserFrequencyStore(url: freqURL)
        let engine = ChineseIMEEngine(lexicon: lexicon, scheme: .xiaohe, userFrequency: store)

        // Type "xnhe" (xiao he) and select "小鹤" if present in candidates, or learn it via UserFrequencyStore
        for ch in "xnhe" { _ = engine.type(ch) }
        let cands = engine.candidates(limit: 30)
        if let xiaohe = cands.first(where: { $0.text == "小鹤" }) {
            _ = engine.select(xiaohe)
            #expect(engine.isEmpty)
            // After selecting "小鹤" twice, it should climb to top-1
            for ch in "xnhe" { _ = engine.type(ch) }
            _ = engine.select(xiaohe)
            for ch in "xnhe" { _ = engine.type(ch) }
            #expect(engine.bestConversion == "小鹤")
        }

        // Verify persistence across store reload
        let reloaded = UserFrequencyStore(url: freqURL)
        let boosted = reloaded.entries(forSyllableKey: "xiao he")
        #expect(!boosted.isEmpty)
    }

    @Test func associationsReturnRelevantContinuations() throws {
        let engine = try Self.makeEngine(scheme: .xiaohe)
        let next = engine.associations(after: "今天", limit: 8)
        #expect(!next.isEmpty)
    }

    @Test @MainActor func typingControllerHandlesXiaoheAndEnglishModes() throws {
        final class FakeInput: TextInput {
            var documentIdentifier: UUID? = UUID()
            var documentContextBeforeInput: String?
            var documentContextAfterInput: String?
            var selectedText: String?
            var buffer = ""
            func insertText(_ text: String) { buffer += text }
            func deleteBackward() { if !buffer.isEmpty { buffer.removeLast() } }
        }

        let fake = FakeInput()
        let controller = TypingController(input: fake, preference: KeyboardTypingPreference(defaultMode: .typing, chineseScheme: .xiaohe))
        controller.tapLetter("n")
        controller.tapLetter("i")
        controller.tapLetter("h")
        controller.tapLetter("c")
        #expect(controller.isComposing)
        #expect(controller.candidates.first?.text == "你好")
        controller.tapSpace()
        #expect(fake.buffer == "你好")
        #expect(!controller.isComposing)

        // Switch to English and test shift + letter
        controller.toggleInputLanguage()
        controller.tapShift()
        controller.tapLetter("a")
        controller.tapLetter("b")
        #expect(fake.buffer == "你好Ab")

        // Backspace deletes committed text when not composing
        controller.tapBackspace()
        #expect(fake.buffer == "你好A")
    }
}
