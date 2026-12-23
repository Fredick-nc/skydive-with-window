import Foundation

/// `base ^ exponent mod modulus` for the key exchange. No system framework offers it for a modulus that the
/// other side picks. Uses Montgomery's method, so the modulus has to be odd, as every large prime is.
struct ModularPower {
    /// 64 bits each, the least significant first.
    private typealias Limbs = [UInt64]

    private let modulus: Limbs
    /// -1 / modulus, mod 2⁶⁴
    private let inverse: UInt64
    private let byteCount: Int

    init(modulus: Data) {
        byteCount = modulus.count
        self.modulus = Self.limbs(modulus, count: (modulus.count + 7) / 8)
        precondition(self.modulus[0] & 1 == 1)
        // Newton's method doubles the number of right bits each time, from 3 to 96.
        var inverse = self.modulus[0]
        for _ in 0..<5 { inverse = inverse &* (2 &- self.modulus[0] &* inverse) }
        self.inverse = 0 &- inverse
    }

    /// Big-endian in and out. The result is as long as the modulus.
    func callAsFunction(_ base: Data, _ exponent: Data) -> Data {
        // Numbers are kept multiplied by R = 2^(64 × limbs), where a product is cheap to reduce.
        let one = shifted(Self.limbs(Data([1]), count: modulus.count), by: 64 * modulus.count)
        let square = shifted(one, by: 64 * modulus.count)
        let factor = multiply(Self.limbs(base, count: modulus.count), square)
        var result = one
        for byte in exponent {
            for bit in (0..<8).reversed() {
                result = multiply(result, result)
                if byte >> bit & 1 == 1 { result = multiply(result, factor) }
            }
        }
        result = multiply(result, Self.limbs(Data([1]), count: modulus.count))
        return Data(result.reversed().flatMap { limb in Swift.withUnsafeBytes(of: limb.bigEndian, Array.init) }.suffix(byteCount))
    }

    /// `a × b / R mod modulus`
    private func multiply(_ a: Limbs, _ b: Limbs) -> Limbs {
        var total = Limbs(repeating: 0, count: modulus.count + 2)
        for limb in a {
            add(b, times: limb, to: &total)
            // Makes the lowest limb zero, then drops it.
            add(modulus, times: total[0] &* inverse, to: &total)
            total.removeFirst()
            total.append(0)
        }
        return reduced(total)
    }

    private func add(_ limbs: Limbs, times factor: UInt64, to total: inout Limbs) {
        var carry: UInt64 = 0
        for i in limbs.indices {
            let product = factor.multipliedFullWidth(by: limbs[i])
            let (sum, overflow) = product.low.addingReportingOverflow(total[i])
            let (withCarry, secondOverflow) = sum.addingReportingOverflow(carry)
            total[i] = withCarry
            carry = product.high + (overflow ? 1 : 0) + (secondOverflow ? 1 : 0)
        }
        let (sum, overflow) = total[limbs.count].addingReportingOverflow(carry)
        total[limbs.count] = sum
        if overflow { total[limbs.count + 1] += 1 }
    }

    /// `limbs × 2^bits mod modulus`
    private func shifted(_ limbs: Limbs, by bits: Int) -> Limbs {
        (0..<bits).reduce(into: limbs) { value, _ in
            var doubled = Limbs(repeating: 0, count: modulus.count + 2)
            add(value, times: 2, to: &doubled)
            value = reduced(doubled)
        }
    }

    /// Brings a value below twice the modulus below the modulus.
    private func reduced(_ value: Limbs) -> Limbs {
        var difference = value
        var borrow: UInt64 = 0
        for i in value.indices {
            let subtrahend = i < modulus.count ? modulus[i] : 0
            let (first, underflow) = value[i].subtractingReportingOverflow(subtrahend)
            let (second, secondUnderflow) = first.subtractingReportingOverflow(borrow)
            difference[i] = second
            borrow = underflow || secondUnderflow ? 1 : 0
        }
        return Array((borrow == 1 ? value : difference).prefix(modulus.count))
    }

    private static func limbs(_ bigEndian: Data, count: Int) -> Limbs {
        let bytes = [UInt8](bigEndian.reversed())
        return (0..<count).map { limb in
            (0..<8).reduce(UInt64(0)) { value, byte in
                let index = limb * 8 + byte
                return index < bytes.count ? value | UInt64(bytes[index]) << (8 * byte) : value
            }
        }
    }
}
