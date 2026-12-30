extension GuestCPU {
    static func multiply(_ kind: UInt32, _ a: UInt32, _ b: UInt32) -> UInt32 {
        let x = Int64(Int32(bitPattern: a)), y = Int64(Int32(bitPattern: b))
        switch kind {
        case 0: return a &* b
        case 1: return UInt32(truncatingIfNeeded: (x * y) >> 32)
        case 2: return UInt32(truncatingIfNeeded: (x * Int64(b)) >> 32)
        case 3: return UInt32((UInt64(a) * UInt64(b)) >> 32)
        case 4: return b == 0 ? .max : UInt32(truncatingIfNeeded: x / y)
        case 5: return b == 0 ? .max : a / b
        case 6: return b == 0 ? a : UInt32(truncatingIfNeeded: x % y)
        default: return b == 0 ? a : a % b
        }
    }

    static func atomic(_ kind: UInt32, _ a: UInt32, _ b: UInt32) -> UInt32? {
        switch kind {
        case 0: a &+ b
        case 1, 3: b
        case 4: a ^ b
        case 8: a | b
        case 12: a & b
        case 16: Int32(bitPattern: a) < Int32(bitPattern: b) ? a : b
        case 20: Int32(bitPattern: a) > Int32(bitPattern: b) ? a : b
        case 24: min(a, b)
        case 28: max(a, b)
        default: nil
        }
    }

    static func signed(_ value: UInt32, bits: Int) -> UInt32 {
        let shift = 32 - bits
        return UInt32(bitPattern: Int32(bitPattern: value << shift) >> shift)
    }
}
