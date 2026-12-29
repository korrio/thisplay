import AppKit

// MTMR uses the same private AppKit presentation API. Look it up at runtime
// so an unsupported macOS release can still show the comparison window.
final class HardwareBar {
    let bar = NSTouchBar()
    let item = NSCustomTouchBarItem(identifier: .init("local.codex.strip"))
    let view = NSView(frame: NSRect(x: 0, y: 0, width: 1004, height: 30))
    let dateLabel = NSTextField(labelWithString: "")
    let yearLabel = NSTextField(labelWithString: "")
    let cat = RunningCat(frame: NSRect(x: 312, y: 0, width: 93, height: 30))
    var active = false
    var pickCat: (() -> Void)?
    var pickStyle: (() -> Void)?
    let catButton = NSButton()
    var showAbout: (() -> Void)?
    let logoButton = NSButton()
    @objc func openAbout() { showAbout?() }

    let styleButton = NSButton()

    @objc func openCats() { pickCat?() }
    @objc func openStyles() { pickStyle?() }

    func addTarget(_ button: NSButton, _ rect: NSRect, _ title: String, _ action: Selector) {
        button.frame = rect
        button.isTransparent = true
        button.setAccessibilityLabel(title)
        button.target = self
        button.action = action
        view.addSubview(button)
    }
    private var restoreURL: URL?

    init(_ strip: Strip) {
        view.widthAnchor.constraint(equalToConstant: 1004).isActive = true
        view.heightAnchor.constraint(equalToConstant: 30).isActive = true
        // Match the 60-point brightness keys in the original installed preset.
        let keyWidth = 60
        let keyStep = keyWidth + 2
        let controlsEnd = keyStep * 5
        let statusStart = CGFloat(controlsEnd + 154)
        strip.frame = NSRect(x: statusStart, y: 0, width: view.bounds.width - statusStart, height: 30)
        view.addSubview(strip)
        for (i, symbol) in ["sun.min.fill", "sun.max.fill", "speaker.minus.fill", "speaker.plus.fill", "speaker.slash.fill"].enumerated() {
            let fallback = ["sun.min", "sun.max", "speaker.wave.1.fill", "speaker.wave.3.fill", "speaker.slash"][i]
            let button = NSButton(image: NSImage(systemSymbolName: symbol, accessibilityDescription: symbol)
                ?? NSImage(systemSymbolName: fallback, accessibilityDescription: fallback)!,
                target: self, action: #selector(media(_:)))
            button.frame = NSRect(x: i * keyStep, y: 1, width: keyWidth, height: 28)
            button.tag = [3, 2, 1, 0, 7][i]
            view.addSubview(button)
        }
        view.addSubview(cat)
        addTarget(catButton, cat.frame, "Choose cat", #selector(openCats))
        var graph = strip.frame
        graph.size.width = strip.lock.frame.minX
        addTarget(styleButton, graph, "Choose Touch Bar style", #selector(openStyles))
        var logo = graph
        logo.size.width = Strip.logoWidth
        logoButton.isHidden = true
        addTarget(logoButton, logo, "About thisplay", #selector(openAbout))
        for (field, y) in [(dateLabel, 15), (yearLabel, 0)] {
            field.frame = NSRect(x: controlsEnd + 97, y: y, width: 56, height: 15)
            field.alignment = .center
            field.textColor = field === dateLabel ? .white : muted
            field.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
            view.addSubview(field)
        }
        tick()
        item.view = view
        bar.templateItems = [item]
        bar.defaultItemIdentifiers = [item.identifier]
    }

    func tick() {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "d MMM"
        let now = Date()
        dateLabel.stringValue = format.string(from: now)
        format.dateFormat = "yyyy"
        yearLabel.stringValue = format.string(from: now)
    }

    @objc func media(_ sender: NSButton) {
        for state in [0xA, 0xB] {
            let flags = state << 8
            NSEvent.otherEvent(with: .systemDefined, location: .zero,
                modifierFlags: .init(rawValue: UInt(flags)), timestamp: 0,
                windowNumber: 0, context: nil, subtype: 8,
                data1: (sender.tag << 16) | flags, data2: -1)?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    func present() -> Bool {
        let sel = NSSelectorFromString("presentSystemModalTouchBar:placement:systemTrayItemIdentifier:")
        guard let method = class_getClassMethod(NSTouchBar.self, sel),
              class_getClassMethod(NSTouchBar.self, NSSelectorFromString("minimizeSystemModalTouchBar:")) != nil
        else { return false }
        typealias Present = @convention(c) (AnyClass, Selector, NSTouchBar, Int, NSString?) -> Void
        let show = unsafeBitCast(method_getImplementation(method), to: Present.self)
        show(NSTouchBar.self, sel, bar, 1, nil)
        pauseMTMR()
        cat.start()
        active = true
        return true
    }

    // MTMR otherwise re-presents its own bar on each app switch.
    func pauseMTMR() {
        if let mtmr = NSRunningApplication.runningApplications(withBundleIdentifier: "Toxblh.MTMR").first,
           let url = mtmr.bundleURL, mtmr.terminate() {
            restoreURL = url
        }
    }

    func useSystemBar() {
        guard active else { return }
        let sel = NSSelectorFromString("minimizeSystemModalTouchBar:")
        _ = NSTouchBar.perform(sel, with: bar)
        cat.stop()
        active = false
    }

    func dismiss() {
        useSystemBar()
        if let url = restoreURL {
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            task.arguments = ["-gj", url.path]
            try? task.run()
            restoreURL = nil
        }
    }
}
