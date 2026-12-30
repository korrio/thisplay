import AppKit

struct Snapshot: Decodable {
    struct Limit: Decodable { let pct: Double }
    struct Quota: Decodable { let fiveHour, sevenDay: Limit? }
    struct Block: Decodable { let tokens: Int }
    let quota: Quota
    let block: Block
    let context: Double?
    let model: String?
}

let styles = ["Text", "Continuous", "Segmented", "Rainbow", "Aurora · animated"]
let rainbow = NSGradient(colors: [.systemRed, .systemOrange, .systemYellow, .systemGreen,
                                  .systemCyan, .systemBlue, .systemPurple, .systemPink])
let mint = NSColor(srgbRed: 0.26, green: 0.85, blue: 0.69, alpha: 1)
let violet = NSColor(srgbRed: 0.72, green: 0.62, blue: 1, alpha: 1)
let wordmark = Bundle.main.image(forResource: "thisplay-Rainbow.png") ??
    NSImage(contentsOfFile: "native/Assets/thisplay-Rainbow.png")
let muted = NSColor(white: 0.68, alpha: 1)

func pill(_ rect: NSRect, _ color: NSColor, _ radius: CGFloat) {
    color.setFill()
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
}

func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: NSColor = .white) {
    (text as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: [
        .font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: .medium),
        .foregroundColor: color
    ])
}

final class Strip: NSView {
    override var isFlipped: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: 660, height: 30) }
    var styleIndex = 1
    var data: Snapshot? { didSet { needsDisplay = true } }
    var changes: [String: MeterChange] = [:]
    var select: (() -> Void)?
    let lock = NSButton()

    init(_ index: Int) {
        super.init(frame: NSRect(x: 0, y: 0, width: 660, height: 30))
        styleIndex = index
        lock.frame = NSRect(x: 618, y: 0, width: 42, height: 30)
        lock.autoresizingMask = [.minXMargin]
        lock.image = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: "Lock Screen")
        lock.imagePosition = .imageOnly
        lock.contentTintColor = .white
        lock.isBordered = false
        lock.toolTip = "Lock Screen"
        lock.target = self
        lock.action = #selector(lockScreen)
        addSubview(lock)
    }
    required init?(coder: NSCoder) { fatalError() }
    private static let aquario = Bundle.main.image(forResource: "aquario.png") ??
        NSImage(contentsOfFile: "native/Assets/aquario.png")
    private static let animationRect = NSRect(x: 134, y: 3, width: 128, height: 24)
    static let logoWidth: CGFloat = aquario == nil ? 125 : animationRect.maxX
    var aquarioFrame = 25 {
        didSet {
            if oldValue != aquarioFrame && data?.quota.fiveHour == nil {
                setNeedsDisplay(Self.animationRect)
            }
        }
    }

    // The first 0.8s types the name at 30 fps. The two final poses blink the cursor.
    static func frameIndex(at time: TimeInterval) -> Int {
        let tick = Int(time * 30) % 120
        if tick < 24 { return tick }
        if tick < 42 { return 24 }
        return ((tick - 42) / 15).isMultiple(of: 2) ? 25 : 24
    }

    private func drawAquario() {
        guard let image = Self.aquario else { return }
        pill(NSRect(x: 125, y: 5, width: 1, height: 20), muted, 0)
        let height = image.size.height / 26
        let source = NSRect(x: 0, y: CGFloat(25 - aquarioFrame) * height,
                            width: image.size.width, height: height)
        image.draw(in: Self.animationRect, from: source, operation: .sourceOver, fraction: 1,
                   respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])
    }

    var about: (() -> Void)?
    override func mouseDown(with event: NSEvent) {
        let x = convert(event.locationInWindow, from: nil).x
        if data != nil && data?.quota.fiveHour == nil && x < Self.logoWidth {
            about?()
        } else {
            select?()
        }
    }

    @objc func lockScreen() {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        task.arguments = ["-e", "tell application \"System Events\" to key code 12 using {control down, command down}"]
        task.terminationHandler = { process in
            guard process.terminationStatus != 0 else { return }
            DispatchQueue.main.async {
                NSApp.activate(ignoringOtherApps: true)
                let alert = NSAlert()
                alert.messageText = "Couldn’t lock the screen"
                alert.informativeText = "Press Control–Command–Q to lock now. Check thisplay’s Accessibility and Automation permissions in System Settings → Privacy & Security."
                alert.runModal()
            }
        }
        do { try task.run() } catch { NSApp.presentError(error) }
    }

    func meter(_ x: CGFloat, _ name: String, _ value: Double?, _ color: NSColor,
               row: CGFloat? = nil) {
        let stacked = row != nil
        let y = row ?? 7
        let size: CGFloat = stacked ? 11 : 13
        let start = x + 35
        let length = stacked ? max(0, lock.frame.minX - 63 - start) : 92
        label(name, x, y, size, muted)
        guard let value else { label("—", start, y, size); return }
        let change = changes[name]
        let frame = change?.frame(at: ProcessInfo.processInfo.systemUptime)
        let fraction = min(1, max(0, (frame?.value ?? value) / 100))
        if let frame, let change {
            let tint = change.new > change.old ? mint : violet
            pill(NSRect(x: start + length + 5, y: y, width: 53, height: size + 3),
                 tint.withAlphaComponent(0.36 * frame.glow), 4)
            label(change.new > change.old ? "↑" : "↓", start + length + 46, y + 1, 10,
                  tint.withAlphaComponent(frame.glow))
        }
        label((name == "CTX" ? "~" : "") + String(format: "%.0f%%", value),
              start + length + 9, y, size)
        if styleIndex == 0 {
            let font = NSFont(name: "Menlo", size: size) ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
            let glyphs = Array("░▏▎▍▌▋▊▉█")
            let cell = glyphs.map { (String($0) as NSString).size(withAttributes: attributes).width }.max() ?? size
            let count = Int(length / cell)
            let units = Int((fraction * Double(count * 8)).rounded())
            let text = String((0..<count).map { glyphs[min(8, max(0, units - $0 * 8))] })
            (text as NSString).draw(at: NSPoint(x: start, y: y), withAttributes: attributes)
        } else {
            drawTrack(start, y + 4, length, stacked ? 6 : 8, fraction, color)
        }
    }

    func drawTrack(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat,
                   _ fraction: CGFloat, _ color: NSColor) {
        let track = NSRect(x: x, y: y, width: width, height: height)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: track, xRadius: height / 2, yRadius: height / 2).addClip()
        pill(track, NSColor(white: 0.21, alpha: 1), 0)
        let fill = NSRect(x: x, y: y, width: fraction * width, height: height)
        if styleIndex == 3 && fraction > 0 {
            rainbow?.draw(in: fill, angle: 0)
        } else if styleIndex == 4 && fraction > 0 {
            let phase = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
                ? 0.0 : ProcessInfo.processInfo.systemUptime * 1.8
            let center = 0.5 + 0.42 * sin(phase + y * 0.1)
            let shine = NSColor.white.blended(withFraction: 0.35, of: color) ?? .white
            let gradient = NSGradient(colors: [color, shine, color, .systemIndigo],
                atLocations: [0, center, center + (1 - center) * 0.6, 1], colorSpace: .deviceRGB)
            gradient?.draw(in: fill, angle: 0)
        } else {
            pill(fill, color, 0)
        }
        if styleIndex == 2 {
            for i in 1..<10 {
                pill(NSRect(x: x + CGFloat(i) * width / 10 - 1, y: y, width: 2, height: height), .black, 0)
            }
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    var sheen: CGFloat?

    private func drawLogo() {
        guard let wordmark, let context = NSGraphicsContext.current?.cgContext else {
            label("thisplay", 31, 6, 15, mint)
            return
        }
        // Isolate the highlight so it only touches the ink, never the black background.
        context.saveGState()
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        let rect = NSRect(x: 9, y: 0, width: 110, height: 30)
        wordmark.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1,
                      respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])
        if let sheen {
            context.setBlendMode(.sourceAtop)
            let clear = NSColor.white.withAlphaComponent(0)
            let glow = NSGradient(colors: [clear, .white.withAlphaComponent(0.75), clear])
            glow?.draw(in: NSRect(x: -22 + sheen * 150, y: 0, width: 34, height: 30), angle: 0)
        }
        context.endTransparencyLayer()
        context.restoreGState()
    }

    override func draw(_ dirtyRect: NSRect) {
        pill(bounds, .black, 0)
        pill(lock.frame.insetBy(dx: 2, dy: 2), NSColor(white: 0.16, alpha: 1), 6)
        guard let data else { label("Reading Codex…", 10, 7, 13); return }
        if let q = data.quota.fiveHour {
            meter(8, "5H", q.pct, .systemBlue)
        } else {
            drawLogo()
            drawAquario()
        }
        let column: CGFloat = data.quota.fiveHour == nil ? Self.logoWidth + 10 : 208
        meter(column, "7D", data.quota.sevenDay?.pct, mint, row: 0)
        meter(column, "CTX", data.context, violet, row: 15)
    }
}

final class Demo: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 724, height: 530),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
    let systemIndex = styles.count
    let systemButton = NSButton()
    var selected = 1
    var usingSystem: Bool { selected == systemIndex }
    let rows = styles.indices.map { Strip($0) }
    let hardware = Strip(1)
    lazy var panel = HardwareBar(hardware)
    let root = NSView(frame: NSRect(x: 0, y: 0, width: 724, height: 530))
    let background = Bundle.main.bundleIdentifier == "local.thisplay.app"
    var exporting: Bool { !background && CommandLine.arguments.count > 3 }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    let styleFile = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config/claude-touch/style")
    let logoView = NSImageView(frame: NSRect(x: 30, y: 475, width: 162, height: 54))
    let logos = ["Rainbow", "Mint", "Pastel", "Original", "Legacy Rainbow", "Legacy Mint", "Legacy Pastel"]
    let logoPicker = NSPopUpButton(frame: NSRect(x: 338, y: 488, width: 136, height: 28))
    let catPicker = NSPopUpButton(frame: NSRect(x: 552, y: 488, width: 140, height: 28))
    var status: NSStatusItem?

    @objc func selectLogo() {
        let name = logoPicker.titleOfSelectedItem ?? "Rainbow"
        let file: String
        if name == "Original" { file = "TouchGPT" }
        else if name.hasPrefix("Legacy ") { file = "touchGPT-" + name.dropFirst(7) }
        else { file = "thisplay-" + name }
        logoView.image = Bundle.main.image(forResource: file + ".png")
        UserDefaults.standard.set(name, forKey: "wordmark")
    }

    lazy var cats: NSWindow = makeCats()
    var previews: [RunningCat] = []
    var catButtons: [NSButton] = []

    func makeCats() -> NSWindow {
        let picker = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 410, height: 282),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        picker.title = "thisplay • Choose a cat"
        picker.isReleasedWhenClosed = false
        picker.delegate = self
        picker.appearance = NSAppearance(named: .darkAqua)
        let caption = NSTextField(labelWithString: "Choose a runner. Its speed follows CPU usage.")
        caption.sizeToFit()
        caption.setFrameOrigin(NSPoint(x: 20, y: 244))
        picker.contentView?.addSubview(caption)
        for (i, style) in CatStyle.allCases.enumerated() {
            let name = style.rawValue
            let x = 20 + (i % 2) * 192
            let y = (1 - i / 2) * 110
            let preview = RunningCat(frame: NSRect(x: x, y: y + 59, width: 178, height: 58))
            preview.bounds = NSRect(x: 0, y: 0, width: 93, height: 30)
            preview.style = style
            preview.wantsLayer = true
            preview.layer?.cornerRadius = 8
            preview.layer?.masksToBounds = true
            picker.contentView?.addSubview(preview)
            previews.append(preview)
            let button = NSButton(radioButtonWithTitle: name, target: self, action: #selector(pickRunner(_:)))
            button.tag = i
            button.frame = NSRect(x: x, y: y + 18, width: 178, height: 27)
            picker.contentView?.addSubview(button)
            catButtons.append(button)
            let tap = NSButton(frame: preview.frame)
            tap.isTransparent = true
            tap.setAccessibilityLabel(name)
            tap.target = self
            tap.tag = i
            tap.action = #selector(pickRunner(_:))
            picker.contentView?.addSubview(tap)
        }
        picker.center()
        return picker
    }

    @objc func pickRunner(_ sender: NSButton) {
        catPicker.selectItem(at: sender.tag)
        selectCat()
    }

    @objc func showCats() {
        cats.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        selectCat()
        previews.forEach { $0.start() }
    }

    func windowWillClose(_ notification: Notification) {
        previews.forEach { $0.stop() }
    }

    @objc func selectCat() {
        panel.cat.style = CatStyle.allCases[catPicker.indexOfSelectedItem]
        for button in catButtons { button.state = button.tag == catPicker.indexOfSelectedItem ? .on : .off }
        UserDefaults.standard.set(panel.cat.style.rawValue, forKey: "catStyle")
    }

    func setupChoices() {
        logoView.imageScaling = .scaleProportionallyUpOrDown
        if background {
            root.addSubview(logoView)
            let button = NSButton(title: "About thisplay", target: self, action: #selector(showAbout))
            button.frame = logoView.frame
            button.isTransparent = true
            button.toolTip = "About thisplay"
            root.addSubview(button)
        }
        logoPicker.addItems(withTitles: logos)
        logoPicker.selectItem(withTitle: UserDefaults.standard.string(forKey: "wordmark") ?? logos[0])
        logoPicker.target = self
        logoPicker.action = #selector(selectLogo)
        catPicker.addItems(withTitles: CatStyle.allCases.map { $0.rawValue })
        let legacy: CatStyle = UserDefaults.standard.bool(forKey: "classicCat") ? .original : .sprint
        let saved = UserDefaults.standard.string(forKey: "catStyle").flatMap(CatStyle.init(rawValue:))
        catPicker.selectItem(withTitle: (saved ?? legacy).rawValue)
        catPicker.target = self
        catPicker.action = #selector(selectCat)
        for (name, picker) in [("Logo", logoPicker), ("Cat", catPicker)] {
            if picker === logoPicker && !background { continue }
            let field = NSTextField(labelWithString: name)
            field.sizeToFit()
            field.setFrameOrigin(NSPoint(x: picker.frame.minX - field.frame.width - 9, y: 494))
            root.addSubview(field)
            root.addSubview(picker)
        }
        selectLogo()
        selectCat()
    }

    var loading = false

    @objc func showSettings() {
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        updateAnimation()
    }

    @objc func resumeBar() {
        guard !usingSystem else { updateAnimation(); return }
        _ = panel.present()
        updateAnimation()
        panel.tick()
        refresh()
    }

    @objc func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [.applicationName: "thisplay"])
    }

    func setupBackground() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        // Keep the shared app icon full size for the standard About panel.
        let icon = NSImage(named: NSImage.applicationIconName)?.copy() as? NSImage
        icon?.size = NSSize(width: 22, height: 22)
        item.button?.image = icon
        item.button?.toolTip = "thisplay"
        let menu = NSMenu()
        for (title, action) in [("Touch Bar Settings…", #selector(showSettings)),
                                ("Restore Touch Bar", #selector(resumeBar))] {
            menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
        }
        menu.addItem(.separator())
        for (index, name) in (styles + ["Default macOS"]).enumerated() {
            let option = menu.addItem(withTitle: name, action: #selector(selectStyle(_:)), keyEquivalent: "")
            option.tag = index
            option.target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Choose Cat…", action: #selector(showCats), keyEquivalent: "").target = self
        menu.addItem(withTitle: "About thisplay", action: #selector(showAbout), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Quit thisplay", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        status = item
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(showSettings),
            name: Notification.Name("local.codex.bar.settings"), object: nil)
        // The existing MTMR login item may start later than thisplay.
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil, queue: .main) { [weak self] note in
            if let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
               app.bundleIdentifier == "Toxblh.MTMR" {
                if self?.usingSystem == true { self?.panel.pauseMTMR() }
                else if self?.panel.active == true { self?.resumeBar() }
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.screensDidSleepNotification,
            object: nil, queue: .main) { [weak self] _ in self?.animation?.invalidate(); self?.panel.cat.stop() }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification,
                     NSWorkspace.screensDidWakeNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(resumeBar),
                name: name, object: nil)
        }
    }
    @objc func pickSystem() { choose(systemIndex) }
    @objc func selectStyle(_ sender: NSMenuItem) { choose(sender.tag) }

    private var changeTimer: Timer?
    private func apply(_ sample: Snapshot) {
        panel.logoButton.isHidden = sample.quota.fiveHour != nil
        let before = hardware.data
        let now = ProcessInfo.processInfo.systemUptime
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        var changes: [String: MeterChange] = [:]
        changes["5H"] = MeterChange(from: before?.quota.fiveHour?.pct, to: sample.quota.fiveHour?.pct, at: now, reduceMotion: reduced)
        changes["7D"] = MeterChange(from: before?.quota.sevenDay?.pct, to: sample.quota.sevenDay?.pct, at: now, reduceMotion: reduced)
        changes["CTX"] = MeterChange(from: before?.context, to: sample.context, at: now, reduceMotion: reduced)
        changeTimer?.invalidate()
        for row in rows + [hardware] {
            row.changes = changes
            row.data = sample
        }
        if before == nil || (before?.quota.fiveHour == nil) != (sample.quota.fiveHour == nil) {
            sweepLogo()
            updateAnimation()
        }
        guard !changes.isEmpty else { return }
        changeTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            let done = ProcessInfo.processInfo.systemUptime - now >= MeterChange.duration
                || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            if done { timer.invalidate() }
            for row in self.rows + [self.hardware] {
                if done { row.changes.removeAll() }
                if row === self.hardware || self.window.isVisible { row.needsDisplay = true }
            }
        }
    }

    private var sweepTimer: Timer?
    private func sweepLogo() {
        guard hardware.data?.quota.fiveHour == nil, panel.active,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let start = ProcessInfo.processInfo.systemUptime
        sweepTimer?.invalidate()
        sweepTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 24, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            let phase = (ProcessInfo.processInfo.systemUptime - start) / 1.5
            let done = phase >= 1 || !self.panel.active || self.hardware.data?.quota.fiveHour != nil
                || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            self.hardware.sheen = done ? nil : phase
            self.hardware.needsDisplay = true
            if done { timer.invalidate() }
        }
    }

    var animation: Timer?
    func updateAnimation() {
        animation?.invalidate()
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            for row in rows + [hardware] { row.aquarioFrame = 25 }
            return
        }
        let showLogo = hardware.data?.quota.fiveHour == nil
        guard window.isVisible || (panel.active && (showLogo || selected == 4)) else { return }
        animation = Timer.scheduledTimer(withTimeInterval: 1.0 / (showLogo ? 30 : 20), repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            let preview = self.window.isVisible && !self.window.isMiniaturized
            let live = self.panel.active && !self.usingSystem
            guard preview || live else { timer.invalidate(); return }
            if showLogo {
                let index = Strip.frameIndex(at: ProcessInfo.processInfo.systemUptime)
                if preview { for row in self.rows { row.aquarioFrame = index } }
                if live { self.hardware.aquarioFrame = index }
            }
            if preview { self.rows[4].needsDisplay = true }
            if live && self.selected == 4 { self.hardware.needsDisplay = true }
        }
    }

    var headings: [NSTextField] = []

    func applicationWillTerminate(_ notification: Notification) {
        if !exporting { panel.dismiss() }
    }

    func choose(_ i: Int) {
        if background {
            try? FileManager.default.createDirectory(at: styleFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? String(i).write(to: styleFile, atomically: true, encoding: .utf8)
        }
        let previous = selected
        selected = i
        if usingSystem {
            panel.pauseMTMR()
            panel.useSystemBar()
        } else {
            hardware.styleIndex = i
            if previous == systemIndex && !exporting { _ = panel.present() }
        }
        systemButton.title = (usingSystem ? "✓  " : "") + "06    Default macOS"

        hardware.needsDisplay = true
        for option in status?.menu?.items.dropFirst(3).prefix(styles.count + 1) ?? [] {
            option.state = option.tag == i ? .on : .off
        }
        updateAnimation()
        for (j, row) in rows.enumerated() {
            headings[j].textColor = i == j ? mint : muted
            row.layer?.borderColor = mint.cgColor
            row.layer?.borderWidth = i == j ? 1 : 0
        }
    }

    func text(_ string: String, _ y: CGFloat, _ size: CGFloat, _ color: NSColor) {
        let field = NSTextField(labelWithString: string)
        field.font = .systemFont(ofSize: size, weight: .medium)
        field.textColor = color
        field.sizeToFit()
        field.setFrameOrigin(NSPoint(x: 32, y: y))
        root.addSubview(field)
        if size == 12 { headings.append(field) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        window.title = "thisplay • Touch Bar Styles"
        window.contentView = root
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor(white: 0.09, alpha: 1).cgColor
        if !exporting { setupChoices() }
        if !background { text("thisplay", 480, 21, .white) }
        text(background ? "Select a style. Closing this window keeps the Touch Bar running. 🔒 locks your Mac."
                        : "Select a row to update the Touch Bar. Close to exit. Lock buttons lock your Mac.", 456, 13, muted)
        for (i, row) in rows.enumerated() {
            let y = CGFloat(383 - i * 72)
            text(String(format: "%02d    ", i + 1) + styles[i], y + 37, 12, i == 1 ? mint : muted)
            row.setFrameOrigin(NSPoint(x: 32, y: y))
            row.wantsLayer = true
            row.layer?.cornerRadius = 7
            row.layer?.masksToBounds = true
            row.about = { [weak self] in self?.showAbout() }
            row.select = { [weak self] in self?.choose(i) }
            root.addSubview(row)
        }
        systemButton.frame = NSRect(x: 26, y: 36, width: 182, height: 34)
        systemButton.bezelStyle = .rounded
        systemButton.tag = systemIndex
        systemButton.target = self
        systemButton.action = #selector(pickSystem)
        root.addSubview(systemButton)
        let hint = NSTextField(labelWithString: "Use the system layout. Switch back from the thisplay menu bar icon.")
        hint.font = .systemFont(ofSize: 12)
        hint.textColor = muted
        hint.sizeToFit()
        hint.setFrameOrigin(NSPoint(x: 216, y: 47))
        root.addSubview(hint)
        text("5H   Plan quota                     7D   Weekly quota used                CTX   Estimated context used", 13, 11, muted)
        let saved = (try? String(contentsOf: styleFile, encoding: .utf8)).flatMap { Int($0) } ?? 1
        if background { setupBackground() }
        choose((0...systemIndex).contains(saved) && !exporting ? saved : (exporting ? 3 : 1))
        window.center()
        panel.showAbout = { [weak self] in self?.showAbout() }
        panel.pickStyle = { [weak self] in self?.showSettings() }
        panel.pickCat = { [weak self] in self?.showCats() }
        if !CommandLine.arguments.contains("--login") { showSettings() }
        if !exporting {
            if !usingSystem && !panel.present() {
                let alert = NSAlert()
                alert.messageText = "System Touch Bar unavailable. Showing the window only."
                alert.runModal()
            }
            Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in self?.panel.tick(); self?.sweepLogo() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil, queue: .main) { [weak self] _ in self?.updateAnimation() }
        refresh()
        Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func refresh() {
        guard !loading else { return }
        loading = true
        DispatchQueue.global().async {
            let process = Process()
            let output = Pipe()
            if self.background {
                process.executableURL = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/node")
                process.arguments = [Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/codex.js").path, "graph"]
            } else {
                process.executableURL = URL(fileURLWithPath: CommandLine.arguments[1])
                process.arguments = [CommandLine.arguments[2], "graph"]
            }
            process.standardOutput = output
            do {
                try process.run()
                let bytes = output.fileHandleForReading.readDataToEndOfFile()
                let sample = try JSONDecoder().decode(Snapshot.self, from: bytes)
                DispatchQueue.main.async {
                    self.loading = false
                    self.window.title = "thisplay • " + (sample.model ?? "No recent session")
                    self.apply(sample)
                    if self.exporting { self.exportPreview() }
                }
            } catch {
                DispatchQueue.main.async {
                    self.loading = false
                    self.window.title = "thisplay • Unable to load usage"
                    if self.exporting { exit(1) }
                }
            }
        }
    }

    func exportPreview() {
        root.displayIfNeeded()
        guard let image = root.bitmapImageRepForCachingDisplay(in: root.bounds) else { exit(1) }
        root.cacheDisplay(in: root.bounds, to: image)
        do {
            let png = image.representation(using: .png, properties: [:])!
            try png.write(to: URL(fileURLWithPath: CommandLine.arguments[3]))
            NSApp.terminate(nil)
        } catch { exit(1) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { !background }
}

#if !TESTING
@main
struct Main {
    static func main() {
        let app = NSApplication.shared
        let delegate = Demo()
        app.delegate = delegate
        app.setActivationPolicy(delegate.background ? .accessory : .regular)
        withExtendedLifetime(delegate) { app.run() }
    }
}
#endif
