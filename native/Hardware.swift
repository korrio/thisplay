import AppKit
import AudioToolbox

enum MediaControl: Int {
    case brighter = 2, dimmer = 3, louder = 0, quieter = 1, mute = 7

    private static let displayServices = dlopen(
        "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)

    static var display: CGDirectDisplayID {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count)
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }

    static func brightness(_ display: CGDirectDisplayID, set level: Float? = nil) -> Float? {
        typealias Get = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
        typealias Set = @convention(c) (UInt32, Float) -> Int32
        guard let lib = displayServices, let read = dlsym(lib, "DisplayServicesGetBrightness") else { return nil }
        if let level {
            guard let write = dlsym(lib, "DisplayServicesSetBrightness"),
                  unsafeBitCast(write, to: Set.self)(display, level) == 0 else { return nil }
        }
        var value: Float = 0
        return unsafeBitCast(read, to: Get.self)(display, &value) == 0 ? value : nil
    }

    static func audio<T: Numeric>(_ device: AudioObjectID, _ selector: AudioObjectPropertySelector,
                                  set value: T? = nil) -> T? {
        let scope = device == kAudioObjectSystemObject ? kAudioObjectPropertyScopeGlobal : kAudioDevicePropertyScopeOutput
        var address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
        var size = UInt32(MemoryLayout<T>.size)
        if var value {
            let status = withUnsafePointer(to: &value) {
                AudioObjectSetPropertyData(device, &address, 0, nil, size, $0)
            }
            guard status == noErr else { return nil }
        }
        var result: T = 0
        let status = withUnsafeMutablePointer(to: &result) {
            AudioObjectGetPropertyData(device, &address, 0, nil, &size, $0)
        }
        return status == noErr ? result : nil
    }

    static var output: AudioObjectID? {
        audio(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice)
    }
    static let volume = kAudioHardwareServiceDeviceProperty_VirtualMainVolume

    func apply() -> String? {
        func step(_ level: Float) -> Float {
            min(1, max(0, level + ((self == .brighter || self == .louder) ? 1 : -1) / 16))
        }
        func percent(_ level: Float) -> String { "\(Int((level * 100).rounded()))%" }
        if self == .brighter || self == .dimmer {
            let id = Self.display
            guard let current = Self.brightness(id),
                  let actual = Self.brightness(id, set: step(current)) else { return nil }
            return percent(actual)
        }
        guard let id = Self.output else { return nil }
        let muted: UInt32? = Self.audio(id, kAudioDevicePropertyMute)
        if self == .mute {
            guard let muted, let actual: UInt32 = Self.audio(id, kAudioDevicePropertyMute, set: muted == 0 ? UInt32(1) : 0) else { return nil }
            return actual == 0 ? "On" : "Muted"
        }
        guard let level: Float = Self.audio(id, Self.volume),
              let actual = Self.audio(id, Self.volume, set: step(level)) else { return nil }
        if muted == 1 && self == .louder {
            let _: UInt32? = Self.audio(id, kAudioDevicePropertyMute, set: UInt32(0))
        }
        return percent(actual)
    }
}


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
            let controls: [MediaControl] = [.dimmer, .brighter, .quieter, .louder, .mute]
            button.tag = controls[i].rawValue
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

    private var feedback = [Int: DispatchWorkItem]()

    @objc func media(_ sender: NSButton) {
        guard let control = MediaControl(rawValue: sender.tag) else { return }
        let value = control.apply()
        let fallback = value == nil && CGPreflightPostEventAccess()
        if fallback {
            sendMediaKey(sender.tag)
        }
        feedback[sender.tag]?.cancel()
        sender.title = value ?? (fallback ? "Key" : "N/A")
        sender.imagePosition = .noImage
        let reset = DispatchWorkItem { [weak sender] in sender?.imagePosition = .imageOnly }
        feedback[sender.tag] = reset
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: reset)
    }

    private func sendMediaKey(_ tag: Int) {
        for state in [0xA, 0xB] {
            let flags = state << 8
            NSEvent.otherEvent(with: .systemDefined, location: .zero,
                modifierFlags: .init(rawValue: UInt(flags)), timestamp: 0,
                windowNumber: 0, context: nil, subtype: 8,
                data1: (tag << 16) | flags, data2: -1)?.cgEvent?.post(tap: .cghidEventTap)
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
