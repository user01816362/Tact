import Foundation

struct GuestCPU: Codable, Sendable {
    static let base: UInt32 = 0x80000000
    static let size = 64 * 1024 * 1024
    var x = [UInt32](repeating: 0, count: 32)
    var pc = GuestCPU.base
    var privileged = true
    var status: UInt32 = 0
    var vector: UInt32 = 0
    var scratch: UInt32 = 0
    var cause: UInt32 = 0
    var savedPC: UInt32 = 0
    var bad: UInt32 = 0
    var enable: UInt32 = 0
    var counter: UInt64 = 0
    var ticks: UInt64 = 0
    var compare = UInt64.max
    var reservation: UInt32?
    var waiting = false
    var halted = false
    var reboot = false
    var uart: UInt32 = 0
    var divisor: UInt32?
    var transmitterReady: Bool?
    var serialEnable: UInt32?
    var modemControl: UInt32?
    var serialScratch: UInt32?
    var input = [UInt8]()
    var output = [UInt8]()

    mutating func trap(_ code: UInt32, _ value: UInt32, at address: UInt32) {
        cause = code
        savedPC = address
        bad = value
        status = (status & ~0x1888) | ((status & 8) << 4) | (privileged ? 0x1800 : 0)
        privileged = true
        waiting = false
        pc = vector & ~3
        if code >> 31 != 0 && vector & 3 == 1 { pc &+= (code & 0xff) * 4 }
        if pc < Self.base { halted = true }
    }

    mutating func system(_ op: UInt32, _ operand: UInt32, _ address: UInt32) -> UInt32 {
        let csr = op >> 20, kind = op >> 12 & 7
        if kind == 0 {
            switch csr {
            case 0: trap(privileged ? 11 : 8, 0, at: address)
            case 1: trap(3, address, at: address)
            case 0x302 where privileged:
                pc = savedPC
                privileged = status & 0x1800 != 0
                status = (status & ~0x1888) | ((status & 128) >> 4) | 128
            case 0x105 where privileged: waiting = true
            default: trap(2, op, at: address)
            }
            return 0
        }
        guard privileged || csr & 0x300 == 0 else { trap(2, op, at: address); return 0 }
        let old: UInt32
        switch csr {
        case 0x300: old = status
        case 0x301: old = 0x40101101
        case 0x304: old = enable
        case 0x305: old = vector
        case 0x340: old = scratch
        case 0x341: old = savedPC
        case 0x342: old = cause
        case 0x343: old = bad
        case 0x344: old = ticks >= compare ? 128 : 0
        case 0xb00, 0xc00, 0xb02, 0xc02: old = UInt32(truncatingIfNeeded: counter)
        case 0xb80, 0xc80, 0xb82, 0xc82: old = UInt32(counter >> 32)
        case 0xc01: old = UInt32(truncatingIfNeeded: ticks)
        case 0xc81: old = UInt32(ticks >> 32)
        case 0xf11...0xf15, 0x306, 0x310, 0x3a0...0x3ef: old = 0
        default: trap(2, op, at: address); return 0
        }
        let value = kind & 4 == 0 ? operand : (op >> 15) & 31
        let next = kind & 3 == 1 ? value : (kind & 3 == 2 ? old | value : old & ~value)
        switch csr {
        case 0x300: status = next
        case 0x304: enable = next
        case 0x305: vector = next
        case 0x340: scratch = next
        case 0x341: savedPC = next
        case 0x342: cause = next
        case 0x343: bad = next
        default: break
        }
        return old
    }
}
