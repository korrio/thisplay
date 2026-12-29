import AppKit

enum CatStyle: String, CaseIterable {
    case sprint = "Sprint", original = "Original", dash = "RunCat Style", comet = "Rainbow Comet"
}

// CPU samples use aggregate host ticks, with no per-process inspection.
final class RunningCat: NSView {
    private var previous: (busy: UInt64, total: UInt64)?
    private var load = 0.0
    var style: CatStyle = .sprint { didSet { needsDisplay = true } }
    private var cycle = 0.0
    private var frames: Timer?
    private var samples: Timer?

    func sample() {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return }
        let ticks = info.cpu_ticks
        let busy = UInt64(ticks.0) + UInt64(ticks.1) + UInt64(ticks.3)
        let total = busy + UInt64(ticks.2)
        if let old = previous, total > old.total, busy >= old.busy {
            load = min(1, Double(busy - old.busy) / Double(total - old.total))
        }
        previous = (busy, total)
        needsDisplay = true
    }

    func start() {
        stop()
        sample()
        samples = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.sample() }
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        frames = Timer.scheduledTimer(withTimeInterval: 1.0 / 20, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.cycle = (self.cycle + (0.65 + self.load * 2.6) / 20).truncatingRemainder(dividingBy: 1)
            self.needsDisplay = true
        }
    }

    func stop() {
        frames?.invalidate()
        samples?.invalidate()
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()
        switch style {
        case .sprint: sprint()
        case .original: original()
        case .dash: dash()
        case .comet: comet()
        }
        label("CPU", 59, 15, 9, muted)
        label(String(format: "%.0f%%", load * 100), 56, 2, 11)
    }

    // Eight poses alternate flight, front contact, compression and push-off.
    private func sprint() {
        let i = Int(cycle * 8) % 8
        let h: CGFloat = [14, 13, 12, 12, 13, 14, 13, 14][i]
        let stretch: CGFloat = [3, 2, 1, 0, -2, -1, 0, 2][i]
        let hip = 23 - stretch
        let shoulder = 36 + stretch
        func pt(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }
        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ height: CGFloat) {
            NSBezierPath(ovalIn: NSRect(x: x, y: y, width: w, height: height)).fill()
        }
        func paw(_ front: Bool, _ far: Bool) {
            let step = (i + (far ? 1 : 0)) % 8
            let xs: [CGFloat] = front ? [9, 7, 2, -4, -7, -3, 3, 8] : [-10, -8, -2, 4, 7, 2, -4, -9]
            let ys: [CGFloat] = front ? [10, 5, 2, 2, 6, 9, 10, 11] : [8, 6, 6, 7, 5, 2, 2, 5]
            let base = front ? shoulder : hip
            let end = pt(base + xs[step], ys[step])
            let limb = NSBezierPath()
            limb.move(to: pt(base, h))
            limb.curve(to: end, controlPoint1: pt(base + (front ? -4 : 5), h - 4),
                       controlPoint2: pt(end.x - 3, end.y + 2))
            limb.line(to: pt(end.x + 1.2, end.y))
            limb.lineCapStyle = .round
            limb.lineWidth = 3.6
            NSColor(white: far ? 0.62 : 1, alpha: 1).setStroke()
            limb.stroke()
        }
        paw(false, true)
        paw(true, true)
        let tail = NSBezierPath()
        tail.move(to: pt(hip, h))
        tail.curve(to: pt(3, 14 + 3 * sin(cycle * 6.28)), controlPoint1: pt(14, h - 1),
                   controlPoint2: pt(10, 19 + 2 * cos(cycle * 6.28)))
        tail.lineCapStyle = .round
        tail.lineWidth = 3.4
        NSColor.white.setStroke()
        tail.stroke()
        NSColor.white.setFill()
        oval(hip - 5, h - 5, shoulder - hip + 11, 11)
        oval(hip - 5, h - 6, 12, 12)
        paw(false, false)
        paw(true, false)
        let x = shoulder + 4
        oval(x - 6, h - 1, 14, 12)
        let ears = NSBezierPath()
        for offset: CGFloat in [-6, 1] {
            ears.move(to: pt(x + offset, h + 6))
            ears.line(to: pt(x + offset + 1, h + 14))
            ears.line(to: pt(x + offset + 6, h + 8))
            ears.close()
        }
        ears.fill()
        NSColor.black.setFill()
        oval(x - 1, h + 5, 2, 2.5)
        oval(x + 4, h + 5, 2, 2.5)
    }

    private func original() {
        let a = cycle * 2 * Double.pi
        let y = 13.5 + 1.5 * cos(2 * a)
        func point(_ x: Double, _ h: Double) -> NSPoint { NSPoint(x: x, y: h) }
        func leg(_ x: Double, _ phase: Double, _ front: Bool, _ far: Bool) {
            let path = NSBezierPath()
            let reach = 7 * cos(phase)
            let lift = 6 * max(0, sin(phase))
            path.move(to: point(x, y))
            path.line(to: point(x + reach * 0.45 + (front ? -2 : 2), 8 + lift * 0.6))
            path.line(to: point(x + reach, 4 + lift))
            path.line(to: point(x + reach + 2, 4 + lift))
            path.lineWidth = 3
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            NSColor(white: far ? 0.55 : 1, alpha: 1).setStroke()
            path.stroke()
        }
        leg(23, a + 1.2, false, true)
        leg(37, a + 4.2, true, true)
        let tail = NSBezierPath()
        tail.move(to: point(23, y))
        tail.curve(to: point(4, 20 + 3 * sin(a)), controlPoint1: point(12, y - 5),
                   controlPoint2: point(12, 26 + 3 * cos(a)))
        tail.lineWidth = 3
        tail.lineCapStyle = .round
        NSColor.white.setStroke()
        tail.stroke()
        NSColor.white.setFill()
        NSBezierPath(ovalIn: NSRect(x: 17, y: y - 5, width: 26, height: 11)).fill()
        let head = NSBezierPath()
        head.move(to: point(36, y + 1))
        for (x, h) in [(36, 12), (41, 9), (45, 12), (46, 6), (49, 4), (47, 1), (42, -1)] {
            head.line(to: point(Double(x), y + Double(h)))
        }
        head.close()
        head.fill()
        NSColor.black.setFill()
        NSBezierPath(ovalIn: NSRect(x: 43, y: y + 4, width: 2, height: 2)).fill()
        leg(23, a, false, false)
        leg(37, a + 3, true, false)
    }
    // The spine flexes as the hind paws come under the body.
    private func dash() {
        let phase = cycle * 2 * Double.pi
        let stretch = cos(phase)
        let hip = 20 - 3 * stretch
        let shoulder = 37 + 2 * stretch
        let height = 13 + 1.5 * cos(2 * phase)
        let back = NSBezierPath()
        back.move(to: NSPoint(x: hip, y: height))
        back.curve(to: NSPoint(x: shoulder, y: height),
                   controlPoint1: NSPoint(x: 25, y: height + 3 - 4 * stretch),
                   controlPoint2: NSPoint(x: 32, y: height + 2 - 3 * stretch))
        back.lineCapStyle = .round
        back.lineWidth = 9
        NSColor.white.setStroke()
        back.stroke()
        let tail = NSBezierPath()
        tail.move(to: NSPoint(x: hip, y: height))
        tail.curve(to: NSPoint(x: 2, y: 19 + 5 * sin(phase)),
                   controlPoint1: NSPoint(x: 11, y: height + 1),
                   controlPoint2: NSPoint(x: 9, y: 25 - 4 * stretch))
        tail.lineCapStyle = .round
        tail.lineWidth = 2.7
        tail.stroke()
        for front in [false, true] {
            for offset in [-0.28, 0.28] {
                let a = phase + offset
                let base = front ? shoulder : hip
                let side = front ? 1.0 : -1.0
                let x = base + side * 11 * cos(a)
                let y = 7 - side * 4.8 * sin(a)
                let leg = NSBezierPath()
                leg.move(to: NSPoint(x: base, y: height))
                leg.line(to: NSPoint(x: (base + x) / 2 - side * 3, y: (height + y) / 2))
                leg.line(to: NSPoint(x: x, y: y))
                leg.line(to: NSPoint(x: x + 2, y: y))
                leg.lineJoinStyle = .round
                leg.lineCapStyle = .round
                leg.lineWidth = 3.1
                leg.stroke()
            }
        }
        let head = NSBezierPath()
        head.move(to: NSPoint(x: shoulder, y: height))
        for (x, y) in [(0, 11), (4, 8), (8, 11), (9, 5), (12, 3), (10, 0), (5, -1)] {
            head.line(to: NSPoint(x: shoulder + Double(x), y: height + Double(y)))
        }
        head.close()
        NSColor.white.setFill()
        head.fill()
        NSColor.black.setFill()
        NSRect(x: shoulder + 6, y: height + 4, width: 2, height: 2).fill()
    }

    private func comet() {
        let phase = cycle * 2 * Double.pi
        let colors: [NSColor] = [.systemRed, .systemOrange, .systemYellow, .systemGreen, .cyan, .systemPurple]
        for col in 0..<13 {
            let wave = (2 * sin(phase + Double(col) * 0.5)).rounded()
            for (i, color) in colors.enumerated() {
                color.setFill()
                NSRect(x: Double(2 * col), y: 18 + wave - Double(2 * i), width: 2, height: 2).fill()
            }
        }
        let sprite = [
            "..c.......c..",
            "..cc.....cc..",
            "..ccccccccc..",
            ".ccccccccccc.",
            ".ccc.ccccc.c.",
            ".ccc.ccccc.c.",
            ".cccccwwwccc.",
            "..cccwwwwwc..",
            "cccyyyyyyy...",
            ".ccccwwwccc..",
            "..ccccc..cc.."
        ]
        let bob = Int((2 * sin(phase)).rounded())
        let fur = NSColor(srgbRed: 0.22, green: 0.87, blue: 0.84, alpha: 1)
        for (row, line) in sprite.enumerated() {
            for (col, pixel) in line.enumerated() where pixel != "." {
                (pixel == "c" ? fur : pixel == "w" ? NSColor.white : NSColor.systemYellow).setFill()
                NSRect(x: 23 + 2 * col, y: 24 + bob - 2 * row, width: 2, height: 2).fill()
            }
        }
    }
}
