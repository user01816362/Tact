import Foundation

extension GuestCPU {
    mutating func load(_ address: UInt32, width: Int, ram: UnsafeMutableRawBufferPointer) -> UInt32? {
        let offset = Int(address &- Self.base)
        if offset <= ram.count - width {
            switch width {
            case 1: return UInt32(ram[offset])
            case 2: return UInt32(ram.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
            default: return ram.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
            }
        }
        switch address {
        case 0x10000000: return input.isEmpty ? 0 : UInt32(input.removeFirst())
        case 0x10000003: return uart
        case 0x10000005: return input.isEmpty ? 0x60 : 0x61
        case 0x10000001...0x100000ff: return 0
        case 0x1100bff8: return UInt32(truncatingIfNeeded: ticks)
        case 0x1100bffc: return UInt32(ticks >> 32)
        case 0x11004000: return UInt32(truncatingIfNeeded: compare)
        case 0x11004004: return UInt32(compare >> 32)
        case 0x11000000: return 0
        default: return nil
        }
    }

    mutating func store(_ address: UInt32, _ value: UInt32, width: Int, ram: UnsafeMutableRawBufferPointer) -> Bool {
        let offset = Int(address &- Self.base)
        if offset <= ram.count - width {
            reservation = nil
            switch width {
            case 1: ram[offset] = UInt8(truncatingIfNeeded: value)
            case 2: ram.storeBytes(of: UInt16(truncatingIfNeeded: value), toByteOffset: offset, as: UInt16.self)
            default: ram.storeBytes(of: value, toByteOffset: offset, as: UInt32.self)
            }
            return true
        }
        switch address {
        case 0x10000000:
            if uart & 128 == 0 && output.count < 65536 { output.append(UInt8(truncatingIfNeeded: value)) }
        case 0x10000003: uart = value
        case 0x10000001...0x100000ff, 0x11000000: break
        case 0x11004000: compare = (compare & 0xffffffff00000000) | UInt64(value)
        case 0x11004004: compare = (compare & 0xffffffff) | (UInt64(value) << 32)
        case 0x11100000:
            reboot = value == 0x7777
            halted = reboot || value == 0x5555
        default: return false
        }
        return true
    }
}
