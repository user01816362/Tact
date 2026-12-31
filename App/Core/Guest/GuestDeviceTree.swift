import Foundation

// Flattened Device Tree v17. Reserve the last 16 KiB for firmware data.
struct GuestDeviceTree {
    #if GUEST_BOOT_TEST
    var testShell = false
    #endif
    private var structure = Data()
    private var names = Data()

    private static func cells(_ words: [UInt32]) -> Data {
        var result = Data()
        for value in words {
            var big = value.bigEndian
            withUnsafeBytes(of: &big) { result.append(contentsOf: $0) }
        }
        return result
    }

    private mutating func align() {
        while structure.count % 4 != 0 { structure.append(0) }
    }

    private mutating func begin(_ name: String) {
        structure.append(Self.cells([1]))
        structure.append(contentsOf: name.utf8)
        structure.append(0)
        align()
    }

    private mutating func end() { structure.append(Self.cells([2])) }

    private mutating func property(_ key: String, _ bytes: Data) {
        structure.append(Self.cells([3, UInt32(bytes.count), UInt32(names.count)]))
        names.append(contentsOf: key.utf8)
        names.append(0)
        structure.append(bytes)
        align()
    }

    private mutating func text(_ key: String, _ value: String) { property(key, Data((value + "\0").utf8)) }
    private mutating func words(_ key: String, _ values: UInt32...) { property(key, Self.cells(values)) }

    mutating func build() -> Data {
        begin("")
        words("#address-cells", 1)
        words("#size-cells", 1)
        text("compatible", "riscv-minimal-nommu")
        text("model", "Tact RV32")
        begin("chosen")
        var arguments = "earlycon=uart8250,mmio,0x10000000,1000000 console=ttyS0"
        #if GUEST_BOOT_TEST
        if testShell { arguments += " rdinit=/bin/sh" }
        #endif
        text("bootargs", arguments)
        text("stdout-path", "/soc/serial@10000000")
        end()
        begin("memory@80000000")
        text("device_type", "memory")
        words("reg", GuestCPU.base, UInt32(GuestCPU.size - 16384))
        end()
        begin("cpus")
        words("#address-cells", 1)
        words("#size-cells", 0)
        words("timebase-frequency", 1000000)
        begin("cpu@0")
        text("device_type", "cpu")
        words("reg", 0)
        text("status", "okay")
        text("compatible", "riscv")
        text("riscv,isa", "rv32ima")
        text("mmu-type", "riscv,none")
        begin("interrupt-controller")
        words("#interrupt-cells", 1)
        words("interrupt-controller")
        text("compatible", "riscv,cpu-intc")
        words("phandle", 2)
        end()
        end()
        end()
        begin("soc")
        words("#address-cells", 1)
        words("#size-cells", 1)
        text("compatible", "simple-bus")
        words("ranges")
        begin("serial@10000000")
        words("clock-frequency", 16000000)
        words("reg", 0x10000000, 256)
        text("compatible", "ns16550a")
        end()
        begin("clint@11000000")
        words("interrupts-extended", 2, 3, 2, 7)
        words("reg", 0x11000000, 65536)
        text("compatible", "sifive,clint0\0riscv,clint0")
        end()
        begin("syscon@11100000")
        words("phandle", 4)
        words("reg", 0x11100000, 4096)
        text("compatible", "syscon")
        end()
        for (name, value) in [("poweroff", UInt32(0x5555)), ("reboot", UInt32(0x7777))] {
            begin(name)
            text("compatible", "syscon-" + name)
            words("regmap", 4)
            words("offset", 0)
            words("value", value)
            end()
        }
        end()
        end()
        structure.append(Self.cells([9]))
        let strings = UInt32(56 + structure.count)
        let header = Self.cells([0xd00dfeed, strings + UInt32(names.count), 56, strings, 40, 17, 16, 0,
                                 UInt32(names.count), UInt32(structure.count)])
        return header + Data(count: 16) + structure + names
    }
}
