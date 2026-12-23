import XCTest
@testable import DesktopLink

final class ModularPowerTests: XCTestCase {
    func testSmallNumbers() {
        let power = ModularPower(modulus: Data([0x01, 0xF1])) // 497
        XCTAssertEqual(power(Data([4]), Data([13])), Data([0x01, 0xBD])) // 445
        XCTAssertEqual(power(Data([4]), Data([0])), Data([0, 1]))
    }

    /// Computed with Python's pow().
    func testKnownResult() {
        let modulus = Data(hex: """
            bfd4235992edcf451a1afe878b33e968617959ce3f1f65a8de5271007814e8a25f2dd97f1cfb10f62827688de6a16a3b\
            0d464138a62332553fc1ea36f17fd374c6a5387777330bdbd7210dff076ce2ef87b0b125ec1d7da0a6eb8c9ebd69fe29\
            d76d4330f1446beab0c11fdecb91ce375bc8fbbcbde5c0994164d8399f767c45
            """)
        let base = Data(hex: """
            02a9eba0df561d802a759159fb7ff337f5cae3bf3729c619c60a3cab359eeefb015c33b2df1461aaf8eb18b900745130\
            21da8978206f5c6671e0c07e9e115e4b9e30691c238642ea126a1e48cc11d357c30d8b7628dbd25e63b229f1c4069545\
            de11cc9dea959c212e9c82b1478c281d687c966c377b9aa2bb2edb20035b7399
            """)
        let exponent = Data(hex: """
            ade049548e8a0a8c9632ea6928f6236bf2504b74ba4a0fe75d
            """)
        let result = Data(hex: """
            9422e2c5fb822145c77f806105ceffb6a23ba1591b82b94cf8ebd82308c5ad369a922034e8a383f2d5a2f294e027b283\
            1ac3de25bb90548c924d7458d15b3db0bdf6ce052b55350c247179c9e77d16a2107afef427b0ffed752b6a7d2dcc671f\
            4158b3cbd2a1e12635f58ba5b6ad78c04cc930614221bab415d4c20449e73000
            """)
        XCTAssertEqual(ModularPower(modulus: modulus)(base, exponent), result)
    }

    func testBothSidesOfAKeyExchangeAgree() {
        var modulus = random(512)
        modulus[511] |= 1
        let power = ModularPower(modulus: modulus)
        let (mine, theirs, generator) = (random(64), random(64), Data([2]))
        XCTAssertEqual(power(power(generator, mine), theirs), power(power(generator, theirs), mine))
    }

    private func random(_ count: Int) -> Data { Data((0..<count).map { _ in UInt8.random(in: 0...255) }) }
}

extension Data {
    fileprivate init(hex: String) {
        let digits = Array(hex)
        self.init(stride(from: 0, to: digits.count, by: 2).map { UInt8(String(digits[$0...$0 + 1]), radix: 16)! })
    }
}
