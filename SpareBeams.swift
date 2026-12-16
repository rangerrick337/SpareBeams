// SpareBeams — turns selected displays into soft key/fill lights for calls and recording.
// Launch with the lights off. Use the menu bar bulb to adjust or turn off.
import AppKit

// MARK: - Settings

final class Settings {
    private let d = UserDefaults.standard

    var kelvin: Int {
        get { d.object(forKey: "kelvin") as? Int ?? 4500 }
        set { d.set(newValue, forKey: "kelvin") }
    }
    var brightness: Double {
        get { d.object(forKey: "brightness") as? Double ?? 0.8 }
        set { d.set(newValue, forKey: "brightness") }
    }
    /// Show the on-screen temperature switcher on the top display.
    var showSwitcher: Bool {
        get { d.object(forKey: "showSwitcher") as? Bool ?? true }
        set { d.set(newValue, forKey: "showSwitcher") }
    }
    /// Displays the user explicitly turned off (by name; IDs can change between reboots).
    var disabledDisplays: Set<String> {
        get { Set(d.stringArray(forKey: "disabledDisplays") ?? []) }
        set { d.set(Array(newValue), forKey: "disabledDisplays") }
    }
    /// Displays the user explicitly turned on (overrides the built-in-display default).
    var enabledDisplays: Set<String> {
        get { Set(d.stringArray(forKey: "enabledDisplays") ?? []) }
        set { d.set(Array(newValue), forKey: "enabledDisplays") }
    }
}

// MARK: - Color temperature

/// Approximate warm whites on a nominal D65 display. Interpolate in sRGB.
/// The display profile and backlight determine the light that reaches the user.
func colorFor(kelvin: Int, brightness: Double) -> NSColor {
    let stops: [(Int, Double, Double)] = [
        (2700, 0.65, 0.34), (3200, 0.72, 0.48), (4000, 0.81, 0.65),
        (4500, 0.855, 0.735), (5000, 0.895, 0.81), (5600, 0.94, 0.89),
        (6500, 1, 1)
    ]
    let k = min(6500, max(2700, kelvin))
    let hi = stops.firstIndex { $0.0 >= k } ?? stops.count - 1
    let a = stops[max(0, hi - 1)], b = stops[hi]
    let fraction = Double(k - a.0) / Double(max(1, b.0 - a.0))
    let level = min(1, max(0.1, brightness))
    return NSColor(srgbRed: level, green: level * (a.1 + fraction * (b.1 - a.1)),
                   blue: level * (a.2 + fraction * (b.2 - a.2)), alpha: 1)
}

// MARK: - Screen helpers

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
    var isBuiltIn: Bool { CGDisplayIsBuiltin(displayID) != 0 }
    /// The primary display (menu bar), not merely the one with keyboard focus.
    var isMain: Bool { CGDisplayIsMain(displayID) != 0 }
    /// Name that stays stable across launches; disambiguates identical monitor models by position.
    var stableName: String {
        let same = NSScreen.screens.filter { $0.localizedName == localizedName }
            .sorted { $0.frame.minX < $1.frame.minX }
        if same.count > 1, let i = same.firstIndex(of: self) {
            return "\(localizedName) #\(i + 1)"
        }
        return localizedName
    }
}

// MARK: - Light window

final class LightView: NSView {
    var onDismiss: (() -> Void)?
    var onStep: ((Int) -> Void)?
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53: onDismiss?()        // Esc
        case 123: onStep?(-1)        // ←
        case 124: onStep?(1)         // →
        default: super.keyDown(with: event)
        }
    }
    override func mouseDown(with event: NSEvent) {
        // Restore just this display's light without disturbing the ordering on
        // the other displays. Escape and the menu remain available to turn off.
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(self)
    }
}

/// Slider that responds to the first click even when the app is inactive.
final class FirstClickSlider: NSSlider {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Small dark pill with a Kelvin readout and continuous temperature slider.
final class TemperatureSwitcher: NSVisualEffectView {
    let label = NSTextField(labelWithString: "")
    let slider: FirstClickSlider

    init(target: AnyObject, action: Selector) {
        slider = FirstClickSlider(value: 4500, minValue: 2700, maxValue: 6500,
                                  target: target, action: action)
        super.init(frame: .zero)
        material = .hudWindow
        appearance = NSAppearance(named: .vibrantDark)
        blendingMode = .withinWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 14

        label.font = .monospacedDigitSystemFont(ofSize: 28, weight: .semibold)
        label.textColor = .white
        label.alignment = .center
        slider.isContinuous = true
        slider.controlSize = .large
        slider.setAccessibilityLabel("Color temperature")
        slider.widthAnchor.constraint(equalToConstant: 360).isActive = true
        let endpoints = NSStackView(views: [
            NSTextField(labelWithString: "2700K · Warm"),
            NSTextField(labelWithString: "Cool white · 6500K")
        ])
        endpoints.distribution = .equalSpacing
        let hint = NSTextField(labelWithString: "← → to fine-tune  ·  Esc to turn off")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.alignment = .center

        let stack = NSStackView(views: [label, slider, endpoints, hint])
        stack.orientation = .vertical
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        setFrameSize(stack.fittingSize)
    }
    required init?(coder: NSCoder) { fatalError() }

    func show(kelvin: Int) {
        label.stringValue = "\(kelvin)K"
        slider.doubleValue = Double(kelvin)
    }
}

final class LightWindow: NSWindow {
    var switcher: TemperatureSwitcher?

    /// Places the switcher centered horizontally, a quarter of the way up the screen
    /// (clear of the phone cradle at the bottom edge).
    func addSwitcher(_ s: TemperatureSwitcher) {
        guard let view = contentView else { return }
        let size = s.frame.size
        s.setFrameOrigin(NSPoint(x: (view.bounds.width - size.width) / 2,
                                 y: view.bounds.height * 0.25))
        s.autoresizingMask = [.minXMargin, .maxXMargin, .minYMargin, .maxYMargin]
        view.addSubview(s)
        switcher = s
    }

    override var canBecomeKey: Bool { true }

    init(screen: NSScreen, color: NSColor, onDismiss: @escaping () -> Void) {
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        setFrame(screen.frame, display: false)
        // Ordinary windows let an app selected through Cmd-Tab, Dock, or
        // Spotlight come forward while the other light panels stay visible.
        level = .normal
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        isOpaque = true
        hasShadow = false
        isReleasedWhenClosed = false
        backgroundColor = color
        let view = LightView(frame: NSRect(origin: .zero, size: screen.frame.size))
        view.onDismiss = onDismiss
        contentView = view
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let settings = Settings()
    var statusItem: NSStatusItem!
    var windows: [LightWindow] = []
    var isOn: Bool { !windows.isEmpty }

    let kelvinPresets: [(Int, String)] = [
        (3200, "Warm (3200K)"),
        (4000, "Warm-neutral (4000K)"),
        (4500, "Natural (4500K)"),
        (5000, "Neutral (5000K)"),
        (5600, "Daylight (5600K)"),
        (6500, "Cool / screen white (6500K)"),
    ]
    let brightnessPresets: [Double] = [1.0, 0.8, 0.6, 0.4, 0.25]

    func applicationDidFinishLaunching(_ note: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        updateIcon()

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)

        statusItem.button?.toolTip = "SpareBeams"
    }

    // Launching the app again from Finder/Spotlight/Dock toggles the lights.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        toggle()
        return false
    }

    func applicationWillTerminate(_ note: Notification) { lightsOff() }

    // MARK: Lights

    func isEnabled(_ screen: NSScreen) -> Bool {
        let name = screen.stableName
        if settings.enabledDisplays.contains(name) { return true }
        if settings.disabledDisplays.contains(name) { return false }
        // Default: every display except the laptop screen and the main display
        // (the one with the menu bar, where the meeting/recording app lives).
        return !screen.isBuiltIn && !screen.isMain
    }

    func lightsOn() {
        lightsOff()
        let color = colorFor(kelvin: settings.kelvin, brightness: settings.brightness)
        for screen in NSScreen.screens where isEnabled(screen) {
            let w = LightWindow(screen: screen, color: color) { [weak self] in self?.lightsOff() }
            (w.contentView as? LightView)?.onStep = { [weak self] in self?.stepKelvin($0) }
            w.orderFrontRegardless()
            windows.append(w)
        }
        // The switcher goes on the highest lit display (your top monitor).
        if settings.showSwitcher,
           let top = windows.max(by: { $0.frame.maxY < $1.frame.maxY }) {
            let s = TemperatureSwitcher(target: self,
                                        action: #selector(switcherChanged(_:)))
            s.show(kelvin: settings.kelvin)
            top.addSwitcher(s)
            // Make it key so the arrow keys work right away.
            NSApp.activate(ignoringOtherApps: true)
            top.makeKeyAndOrderFront(nil)
            top.makeFirstResponder(top.contentView)
        }
        if !settings.showSwitcher { bringForward() }
        updateIcon()
    }

    func lightsOff() {
        windows.forEach { $0.orderOut(nil); $0.close() }
        windows.removeAll()
        updateIcon()
    }

    func refreshColor() {
        let color = colorFor(kelvin: settings.kelvin, brightness: settings.brightness)
        windows.forEach {
            $0.backgroundColor = color
            $0.switcher?.show(kelvin: settings.kelvin)
        }
    }

    @objc func switcherChanged(_ sender: NSSlider) {
        settings.kelvin = Int((sender.doubleValue / 50).rounded() * 50)
        refreshColor()
    }

    /// Arrow keys fine-tune temperature without wrapping at either endpoint.
    func stepKelvin(_ delta: Int) {
        settings.kelvin = min(6500, max(2700, settings.kelvin + delta * 50))
        refreshColor()
    }

    @objc func toggleSwitcher() {
        settings.showSwitcher.toggle()
        if isOn { lightsOn() }
    }

    @objc func bringForward() {
        guard let top = windows.max(by: { $0.frame.maxY < $1.frame.maxY }) else { return }
        NSApp.activate(ignoringOtherApps: true)
        windows.forEach { $0.orderFrontRegardless() }
        top.makeKeyAndOrderFront(nil)
        top.makeFirstResponder(top.contentView)
    }

    @objc func toggle() { isOn ? lightsOff() : lightsOn() }

    @objc func screensChanged() { if isOn { lightsOn() } }

    func updateIcon() {
        let name = isOn ? "lightbulb.fill" : "lightbulb"
        let img = NSImage(systemSymbolName: name, accessibilityDescription: "SpareBeams")
        img?.isTemplate = true
        statusItem?.button?.image = img
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let toggleItem = NSMenuItem(title: isOn ? "Turn Lights Off" : "Turn Lights On",
                                    action: #selector(toggle), keyEquivalent: "l")
        toggleItem.target = self
        menu.autoenablesItems = false
        toggleItem.isEnabled = isOn || NSScreen.screens.contains(where: isEnabled)
        menu.addItem(toggleItem)
        if isOn {
            let restore = NSMenuItem(title: "Bring Lights Forward", action: #selector(bringForward), keyEquivalent: "")
            restore.target = self
            menu.addItem(restore)
        } else if !toggleItem.isEnabled {
            menu.addItem(header("Select a display below to get started"))
        }
        menu.addItem(.separator())

        menu.addItem(header("Color temperature"))
        for (k, label) in kelvinPresets {
            let item = NSMenuItem(title: label, action: #selector(setKelvin(_:)), keyEquivalent: "")
            item.target = self
            item.tag = k
            item.state = settings.kelvin == k ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(sliderItem(min: 2700, max: 6500, value: Double(settings.kelvin),
                                action: #selector(kelvinSlid(_:))))
        menu.addItem(.separator())

        menu.addItem(header("Brightness"))
        for b in brightnessPresets {
            let item = NSMenuItem(title: "\(Int(b * 100))%", action: #selector(setBrightness(_:)),
                                  keyEquivalent: "")
            item.target = self
            item.tag = Int(b * 100)
            item.state = abs(settings.brightness - b) < 0.001 ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(sliderItem(min: 10, max: 100, value: settings.brightness * 100,
                                action: #selector(brightnessSlid(_:))))
        menu.addItem(.separator())

        menu.addItem(header("Light up these displays"))
        for screen in NSScreen.screens {
            let suffix = screen.isMain ? " (main)" : (screen.isBuiltIn ? " (built-in)" : "")
            let item = NSMenuItem(title: screen.stableName + suffix,
                                  action: #selector(toggleDisplay(_:)), keyEquivalent: "")
            item.target = self
            item.tag = Int(screen.displayID)
            item.state = isEnabled(screen) ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())

        let sw = NSMenuItem(title: "Show Temperature Switcher on Top Screen",
                            action: #selector(toggleSwitcher), keyEquivalent: "")
        sw.target = self
        sw.state = settings.showSwitcher ? .on : .off
        menu.addItem(sw)
        menu.addItem(.separator())

        let tip = NSMenuItem(title: "Click a panel to bring it forward · Esc turns lights off",
                             action: nil, keyEquivalent: "")
        tip.isEnabled = false
        menu.addItem(tip)
        let quit = NSMenuItem(title: "Quit SpareBeams", action: #selector(NSApp.terminate(_:)),
                              keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    func header(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    func sliderItem(min: Double, max: Double, value: Double, action: Selector) -> NSMenuItem {
        let slider = NSSlider(value: value, minValue: min, maxValue: max, target: self, action: action)
        slider.isContinuous = true
        slider.frame = NSRect(x: 20, y: 4, width: 200, height: 22)
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 240, height: 30))
        container.addSubview(slider)
        let item = NSMenuItem()
        item.view = container
        return item
    }

    @objc func setKelvin(_ sender: NSMenuItem) { settings.kelvin = sender.tag; refreshColor() }
    @objc func kelvinSlid(_ sender: NSSlider) {
        settings.kelvin = Int((sender.doubleValue / 50).rounded() * 50); refreshColor()
    }
    @objc func setBrightness(_ sender: NSMenuItem) {
        settings.brightness = Double(sender.tag) / 100; refreshColor()
    }
    @objc func brightnessSlid(_ sender: NSSlider) {
        settings.brightness = sender.doubleValue / 100; refreshColor()
    }

    @objc func toggleDisplay(_ sender: NSMenuItem) {
        guard let screen = NSScreen.screens.first(where: { Int($0.displayID) == sender.tag }) else { return }
        let name = screen.stableName
        var on = settings.enabledDisplays, off = settings.disabledDisplays
        if isEnabled(screen) { on.remove(name); off.insert(name) }
        else { off.remove(name); on.insert(name) }
        settings.enabledDisplays = on
        settings.disabledDisplays = off
        if isOn { lightsOn() }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
