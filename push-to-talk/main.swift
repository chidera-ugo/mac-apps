// Push-to-talk: the mic is live only while F5 (dictation key, remapped to F19) is held.
import AppKit
import Carbon
import CoreAudio

func address(_ selector: AudioObjectPropertySelector,
             _ scope: AudioObjectPropertyScope) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
}

var held = false
var enabled = true  // false: mic stays live (triple-tap F5 to switch)
var pressedAt = 0.0
var taps: [Double] = []

// Visual feedback: a brief HUD when the mode changes.
func currentDevice(_ selector: AudioObjectPropertySelector) -> AudioDeviceID {
    var device = AudioDeviceID(0)
    var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    var which = address(selector, kAudioObjectPropertyScopeGlobal)
    AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &which, 0, nil, &size, &device)
    return device
}

func deviceName(_ device: AudioDeviceID) -> String {
    var name: Unmanaged<CFString>?
    var bytes = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    var property = address(kAudioObjectPropertyName, kAudioObjectPropertyScopeGlobal)
    guard AudioObjectGetPropertyData(device, &property, 0, nil, &bytes, &name) == noErr, let name else { return "Unknown" }
    return name.takeRetainedValue() as String
}

func devices(_ scope: AudioObjectPropertyScope) -> [AudioDeviceID] {
    let system = AudioObjectID(kAudioObjectSystemObject)
    var list = address(kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(system, &list, 0, nil, &size) == noErr else { return [] }
    var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
    guard AudioObjectGetPropertyData(system, &list, 0, nil, &size, &ids) == noErr else { return [] }
    return ids.filter {
        var streams = address(kAudioDevicePropertyStreams, scope)
        var bytes: UInt32 = 0
        return AudioObjectGetPropertyDataSize($0, &streams, 0, nil, &bytes) == noErr && bytes > 0
    }
}

// The window shown when the "Push to Talk" app is opened.
final class SettingsWindow: NSObject {
    var window: NSWindow?
    let toggle = NSButton(checkboxWithTitle: "Push-to-talk (hold F5 to speak)", target: nil, action: nil)
    let mic = NSPopUpButton()
    let speaker = NSPopUpButton()

    @objc func show() {
        if window == nil {
            toggle.target = self; toggle.action = #selector(toggled)
            mic.target = self; mic.action = #selector(picked(_:))
            speaker.target = self; speaker.action = #selector(picked(_:))
            let grid = NSGridView(views: [[NSTextField(labelWithString: "Mic"), mic],
                                          [NSTextField(labelWithString: "Speaker"), speaker],
                                          [NSGridCell.emptyContentView, toggle]])
            grid.rowSpacing = 10
            grid.translatesAutoresizingMaskIntoConstraints = false
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 380, height: 140),
                             styleMask: [.titled, .closable], backing: .buffered, defer: false)
            w.title = "Push to Talk"
            w.isReleasedWhenClosed = false
            w.contentView!.addSubview(grid)
            NSLayoutConstraint.activate([
                grid.centerXAnchor.constraint(equalTo: w.contentView!.centerXAnchor),
                grid.centerYAnchor.constraint(equalTo: w.contentView!.centerYAnchor),
                mic.widthAnchor.constraint(equalToConstant: 260),
                speaker.widthAnchor.constraint(equalToConstant: 260),
            ])
            w.center()
            window = w
        }
        update(force: true)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func update(force: Bool = false) {
        guard force || window?.isVisible == true else { return }
        toggle.state = enabled ? .on : .off
        fill(mic, kAudioDevicePropertyScopeInput, kAudioHardwarePropertyDefaultInputDevice)
        fill(speaker, kAudioDevicePropertyScopeOutput, kAudioHardwarePropertyDefaultOutputDevice)
    }

    func fill(_ popup: NSPopUpButton, _ scope: AudioObjectPropertyScope, _ selector: AudioObjectPropertySelector) {
        popup.removeAllItems()
        let current = currentDevice(selector)
        for device in devices(scope) {
            let item = NSMenuItem(title: deviceName(device), action: nil, keyEquivalent: "")
            item.tag = Int(device)
            popup.menu?.addItem(item)
        }
        popup.selectItem(withTag: Int(current))
    }

    @objc func toggled() {
        enabled = toggle.state == .on
        apply()
    }

    @objc func picked(_ popup: NSPopUpButton) {
        var device = AudioDeviceID(popup.selectedTag())
        var which = address(popup === mic ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice,
                            kAudioObjectPropertyScopeGlobal)
        AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &which, 0, nil,
                                   UInt32(MemoryLayout<AudioDeviceID>.size), &device)
        apply()
    }
}
let settings = SettingsWindow()

// Menu bar icon: white = muted, green = talking, orange = push-to-talk off. Click opens settings.
let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

func refreshIcon() {
    let live = held || !enabled
    let image = NSImage(systemSymbolName: live ? "mic.fill" : "mic.slash", accessibilityDescription: "Push-to-talk")
    image?.isTemplate = false
    let color: NSColor = !enabled ? .systemOrange : (live ? .systemGreen : .white)
    statusItem.button?.image = image?.withSymbolConfiguration(.init(paletteColors: [color]))
    statusItem.button?.toolTip = !enabled ? "Push-to-talk off: mic always live" : (live ? "Mic live" : "Mic muted (hold F5)")
}

final class IconClick: NSObject { @objc func click() { settings.show() } }
let iconClick = IconClick()

var hud: NSWindow?
func showHUD(_ text: String, symbol: String, color: NSColor) {
    hud?.orderOut(nil)
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 220, height: 150),
                     styleMask: .borderless, backing: .buffered, defer: false)
    w.isOpaque = false
    w.backgroundColor = .clear
    w.level = .statusBar
    w.ignoresMouseEvents = true
    w.collectionBehavior = [.canJoinAllSpaces, .stationary]
    let blur = NSVisualEffectView(frame: w.contentView!.bounds)
    blur.material = .hudWindow
    blur.state = .active
    blur.wantsLayer = true
    blur.layer?.cornerRadius = 18
    let icon = NSImageView(frame: NSRect(x: 70, y: 60, width: 80, height: 70))
    icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: 52, weight: .regular).applying(.init(paletteColors: [color])))
    let label = NSTextField(labelWithString: text)
    label.font = .systemFont(ofSize: 15, weight: .medium)
    label.alignment = .center
    label.frame = NSRect(x: 10, y: 20, width: 200, height: 24)
    blur.addSubview(icon)
    blur.addSubview(label)
    w.contentView = blur
    if let f = NSScreen.main?.visibleFrame {
        w.setFrameOrigin(NSPoint(x: f.midX - 110, y: f.minY + 120))
    }
    w.alphaValue = 1
    w.orderFrontRegardless()
    hud = w
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
        guard hud === w else { return }
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.3; w.animator().alphaValue = 0 },
                                             completionHandler: { if hud === w { w.orderOut(nil); hud = nil } })
    }
}

func track() {
    let now = ProcessInfo.processInfo.systemUptime
    if held { pressedAt = now; return }
    if now - pressedAt > 0.3 { taps = []; return }  // a hold, not a tap
    taps = taps.filter { now - $0 < 0.8 } + [now]
    if taps.count == 3 {
        taps = []
        enabled.toggle()
        if enabled { showHUD("Push-to-talk on", symbol: "mic.slash.fill", color: .systemGray) }
        else { showHUD("Push-to-talk off", symbol: "mic.fill", color: .systemOrange) }
    }
}

func inputDevices() -> [AudioDeviceID] {
    let system = AudioObjectID(kAudioObjectSystemObject)
    var list = address(kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(system, &list, 0, nil, &size) == noErr else { return [] }
    var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
    guard AudioObjectGetPropertyData(system, &list, 0, nil, &size, &ids) == noErr else { return [] }
    return ids.filter {
        var streams = address(kAudioDevicePropertyStreams, kAudioDevicePropertyScopeInput)
        var bytes: UInt32 = 0
        return AudioObjectGetPropertyDataSize($0, &streams, 0, nil, &bytes) == noErr && bytes > 0
    }
}

func apply() {
    refreshIcon()
    settings.update()
    let wanted: UInt32 = held || !enabled ? 0 : 1
    for device in inputDevices() {
        watch(device)
        var mute = address(kAudioDevicePropertyMute, kAudioDevicePropertyScopeInput)
        var current: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &mute, 0, nil, &size, &current) == noErr, current != wanted else { continue }
        var value = wanted
        let status = AudioObjectSetPropertyData(device, &mute, 0, nil, size, &value)
        if status != noErr { NSLog("ptt-mic: cannot mute input device (%d)", status) }
    }
}

// Calls can unmute a mic behind our back: re-apply when that happens or a mic starts running.
var watched: Set<AudioDeviceID> = []
func watch(_ device: AudioDeviceID) {
    guard watched.insert(device).inserted else { return }
    for var property in [address(kAudioDevicePropertyMute, kAudioDevicePropertyScopeInput),
                         address(kAudioDevicePropertyDeviceIsRunningSomewhere, kAudioObjectPropertyScopeGlobal)] {
        AudioObjectAddPropertyListenerBlock(device, &property, .main) { _, _ in apply() }
    }
}

func hidutil(_ mapping: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/hidutil")
    p.arguments = ["property", "--set", "{\"UserKeyMapping\":[\(mapping)]}"]
    p.standardOutput = FileHandle.nullDevice
    try? p.run()
    p.waitUntilExit()
}
let remap = "{\"HIDKeyboardModifierMappingSrc\":0xC000000CF,\"HIDKeyboardModifierMappingDst\":0x70000006E}"

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
DistributedNotificationCenter.default().addObserver(settings, selector: #selector(SettingsWindow.show),
    name: Notification.Name("local.ptt-mic.show"), object: nil, suspensionBehavior: .deliverImmediately)

var events = [
    EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
    EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
]
InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
    held = GetEventKind(event) == UInt32(kEventHotKeyPressed)
    track()
    apply()
    return noErr
}, events.count, &events, nil, nil)
var hotKey: EventHotKeyRef?
guard RegisterEventHotKey(UInt32(kVK_F19), 0, EventHotKeyID(signature: 0x50545420, id: 1),
                          GetApplicationEventTarget(), 0, &hotKey) == noErr else { exit(1) }

// Mute newly connected or selected input devices too.
var devices = address(kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal)
AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &devices, .main) { _, _ in apply() }
var changed = address(kAudioHardwarePropertyDefaultInputDevice, kAudioObjectPropertyScopeGlobal)
AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &changed, .main) { _, _ in apply() }

// Re-apply the remap periodically so reconnected keyboards get it.
hidutil(remap)
Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in if !held { hidutil(remap) } }

// On stop, restore the key and leave the mic unmuted.
signal(SIGTERM, SIG_IGN)
let term = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
term.setEventHandler { held = true; apply(); hidutil(""); exit(0) }
term.resume()

statusItem.button?.target = iconClick
statusItem.button?.action = #selector(IconClick.click)
apply()
app.run()
