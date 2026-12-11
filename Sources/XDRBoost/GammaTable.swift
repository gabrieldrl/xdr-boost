import CoreGraphics

/// A display's transfer (gamma) table: the last lookup the window server
/// applies to every pixel. Values above 1.0 reach into the EDR headroom.
struct GammaTable {
    var red: [CGGammaValue]
    var green: [CGGammaValue]
    var blue: [CGGammaValue]

    static func current(for display: CGDirectDisplayID) -> GammaTable? {
        let capacity = CGDisplayGammaTableCapacity(display)
        guard capacity > 0 else { return nil }
        var r = [CGGammaValue](repeating: 0, count: Int(capacity))
        var g = r, b = r
        var count: UInt32 = 0
        guard CGGetDisplayTransferByTable(display, capacity, &r, &g, &b, &count) == .success,
              count > 0 else { return nil }
        let n = Int(count)
        return GammaTable(red: Array(r.prefix(n)), green: Array(g.prefix(n)), blue: Array(b.prefix(n)))
    }

    var maxValue: Float {
        max(red.max() ?? 0, green.max() ?? 0, blue.max() ?? 0)
    }

    func scaled(by factor: Float) -> GammaTable {
        GammaTable(red: red.map { $0 * factor },
                   green: green.map { $0 * factor },
                   blue: blue.map { $0 * factor })
    }

    func apply(to display: CGDirectDisplayID) {
        var r = red, g = green, b = blue
        CGSetDisplayTransferByTable(display, UInt32(r.count), &r, &g, &b)
    }

    func isClose(to other: GammaTable, tolerance: Float = 0.002) -> Bool {
        guard red.count == other.red.count else { return false }
        for i in red.indices {
            if abs(red[i] - other.red[i]) > tolerance
                || abs(green[i] - other.green[i]) > tolerance
                || abs(blue[i] - other.blue[i]) > tolerance { return false }
        }
        return true
    }
}
