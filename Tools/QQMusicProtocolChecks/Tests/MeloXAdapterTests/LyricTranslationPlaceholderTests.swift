import Testing
@testable import MeloXIOSModelChecks

/// QQ 译文占位符 `//` 过滤：QQ 的翻译接口对没有对应翻译的行（元数据行、
/// 纯音乐标记等）返回 `//`，解析时必须视为空行，不能附加到主歌词。
@Suite("QQ 译文占位符过滤")
struct LyricTranslationPlaceholderTests {

    @Test("占位符 // 不得附加为翻译")
    func placeholderNotAttached() {
        let lrc = "[00:00.00]作词：周杰伦\n[00:01.00]作曲：周杰伦\n[00:02.00]刮风这天 我试过握着你手\n"
        let translated = "[00:00.00]//\n[00:01.00] // \n[00:02.00]On this windy day I tried holding your hand\n"
        let lines = LyricParser.parse(yrc: "", lrc: lrc, translatedLRC: translated)
        #expect(lines.count == 3)
        #expect(lines[0].translation == nil)
        #expect(lines[1].translation == nil)
        #expect(lines[2].translation == "On this windy day I tried holding your hand")
    }

    @Test("占位符 // 不得附加为罗马音")
    func placeholderNotAttachedAsRomanization() {
        let lrc = "[00:00.00]晴れるなら\n"
        let romanized = "[00:00.00]//\n"
        let lines = LyricParser.parse(yrc: "", lrc: lrc, romanizedLRC: romanized)
        #expect(lines.count == 1)
        #expect(lines[0].romanization == nil)
    }

    @Test("全部为占位符时整段翻译为空")
    func allPlaceholdersYieldNoTranslation() {
        let lrc = "[00:00.00]前奏\n[00:05.00]间奏\n"
        let translated = "[00:00.00]//\n[00:05.00]//\n"
        let lines = LyricParser.parse(yrc: "", lrc: lrc, translatedLRC: translated)
        #expect(lines.allSatisfy { $0.translation == nil })
    }

    @Test("正常翻译行仍然照常附加")
    func realTranslationStillAttaches() {
        let lrc = "[00:00.00]hello world\n"
        let translated = "[00:00.00]世界你好\n"
        let lines = LyricParser.parse(yrc: "", lrc: lrc, translatedLRC: translated)
        #expect(lines[0].translation == "世界你好")
    }
}
