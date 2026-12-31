extension GuestCPU {
    mutating func run(_ count: Int, ram: UnsafeMutableRawBufferPointer) {
        for _ in 0..<count {
            if halted { return }
            if counter & 15 == 0 { ticks &+= 1 }
            // Deliver the timer before retiring the instruction following WFI.
            if waiting {
                guard compare != .max, enable & 128 != 0 else { ticks &+= 1000; return }
                ticks = max(ticks, compare)
            }
            if ticks >= compare && enable & 128 != 0 {
                waiting = false
                if !privileged || status & 8 != 0 { trap(0x80000007, 0, at: pc) }
            }
            let address = pc
            let offset = Int(pc &- Self.base)
            guard offset <= ram.count - 4, offset & 3 == 0 else {
                trap(1, address, at: address)
                return
            }
            let op = ram.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
            counter &+= 1
            pc &+= 4
            let code = op & 127, mode = op >> 12 & 7
            let rd = Int(op >> 7 & 31)
            let a = x[Int(op >> 15 & 31)], b = x[Int(op >> 20 & 31)]
            let imm = Self.signed(op >> 20, bits: 12)
            var result: UInt32 = 0
            switch code {
            case 0x37: result = op & 0xfffff000
            case 0x17: result = address &+ (op & 0xfffff000)
            case 0x6f:
                let high = (op >> 11 & 0x100000) | (op & 0xff000)
                let low = (op >> 9 & 0x800) | (op >> 20 & 0x7fe)
                result = pc
                pc = address &+ Self.signed(high | low, bits: 21)
            case 0x67 where mode == 0:
                result = pc
                pc = (a &+ imm) & ~1
            case 0x63:
                let yes: Bool
                switch mode {
                case 0: yes = a == b
                case 1: yes = a != b
                case 4: yes = Int32(bitPattern: a) < Int32(bitPattern: b)
                case 5: yes = Int32(bitPattern: a) >= Int32(bitPattern: b)
                case 6: yes = a < b
                case 7: yes = a >= b
                default: trap(2, op, at: address); continue
                }
                if yes {
                    let high = (op >> 19 & 0x1000) | (op << 4 & 0x800)
                    let low = (op >> 20 & 0x7e0) | (op >> 7 & 0x1e)
                    pc = address &+ Self.signed(high | low, bits: 13)
                }
                continue
            case 0x13, 0x33:
                let rhs = code == 0x13 ? imm : b
                let shift = rhs & 31
                if code == 0x33 && op >> 25 == 1 {
                    result = Self.multiply(mode, a, b)
                } else {
                    switch mode {
                    case 0: result = code == 0x33 && op >> 25 == 32 ? a &- rhs : a &+ rhs
                    case 1: result = a << shift
                    case 2: result = Int32(bitPattern: a) < Int32(bitPattern: rhs) ? 1 : 0
                    case 3: result = a < rhs ? 1 : 0
                    case 4: result = a ^ rhs
                    case 5: result = op & 0x40000000 == 0 ? a >> shift : UInt32(bitPattern: Int32(bitPattern: a) >> shift)
                    case 6: result = a | rhs
                    default: result = a & rhs
                    }
                }
            case 3:
                let target = a &+ imm
                let width = 1 << Int(mode & 3)
                guard width <= 4, mode < 6, let value = load(target, width: width, ram: ram) else {
                    trap(5, target, at: address); continue
                }
                result = mode < 2 ? Self.signed(value, bits: width * 8) : value
            case 0x23:
                let target = a &+ Self.signed((op >> 20 & 0xfe0) | UInt32(rd), bits: 12)
                if mode > 2 || !store(target, b, width: 1 << Int(mode), ram: ram) { trap(7, target, at: address) }
                continue
            case 0x2f where mode == 2:
                let kind = op >> 27
                guard a >= Self.base, a & 3 == 0, let old = load(a, width: 4, ram: ram) else {
                    trap(7, a, at: address); continue
                }
                result = old
                if kind == 2 { reservation = a }
                else if kind == 3 && reservation != a { result = 1; reservation = nil }
                else if let value = Self.atomic(kind, old, b) {
                    if kind == 3 { result = 0 }
                    _ = store(a, value, width: 4, ram: ram)
                } else { trap(2, op, at: address); continue }
            case 0x73: result = system(op, a, address)
            case 0x0f: continue
            default: trap(2, op, at: address); continue
            }
            if rd != 0 { x[rd] = result }
        }
    }
}
