import XCTest

final class LocalizationTests: XCTestCase {
    private let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func testEveryTextInTheAppHasAChineseTranslationAndNoneIsLeftOver() throws {
        let strings = root.appendingPathComponent("Resources/zh-Hans.lproj/Localizable.strings")
        let translated = try XCTUnwrap(NSDictionary(contentsOf: strings) as? [String: String])
        XCTAssertEqual(try textsInSources().subtracting(translated.keys), [], "not translated")
        XCTAssertEqual(Set(translated.keys).subtracting(try textsInSources()), [], "no longer used")
    }

    private func textsInSources() throws -> Set<String> {
        let sources = root.appendingPathComponent("Sources/SkydiveWindow")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        return try files.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }.reduce(into: []) { texts, file in
            for match in try String(contentsOf: file, encoding: .utf8).matches(of: #/\bL\("([^"]+)"/#) {
                texts.insert(String(match.output.1))
            }
        }
    }
}
