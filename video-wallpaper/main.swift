// Video wallpaper. Loops every video in a folder behind the desktop icons.
// Open the app to pick which videos play, add more, or change the folder.
import AppKit
import AVFoundation
import UniformTypeIdentifiers

let files = FileManager.default
let home = files.homeDirectoryForCurrentUser
let defaultFolder = home.appendingPathComponent("Projects/VideoWallpaper/Loop")
// Read each time, so a change applies while running.
var loopFolder: URL {
    guard let path = UserDefaults.standard.string(forKey: "folder"), !path.isEmpty else { return defaultFolder }
    return URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
}
let cacheFolder = home.appendingPathComponent("Library/Application Support/VideoWallpaper")
let ffmpeg = ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"].first { files.isExecutableFile(atPath: $0) }
let playable: Set<String> = ["mp4", "mov", "m4v"]
let convertible = playable.union(["gif", "webm", "mkv", "avi"])

func list(_ folder: URL) -> [URL] {
    ((try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? [])
        .sorted { $0.lastPathComponent < $1.lastPathComponent }
}

func size(_ url: URL) -> Int {
    (try? files.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
}

// Resize, crop to the screen and drop to 30 fps. Writes to a temp file so a partial result is never played.
func convert(_ source: URL, to target: URL, width: Int, height: Int) -> Bool {
    let temp = target.deletingLastPathComponent().appendingPathComponent("partial.mp4")
    let p = Process()
    p.executableURL = URL(fileURLWithPath: ffmpeg!)
    p.arguments = ["-v", "error", "-nostdin", "-y", "-i", source.path, "-an",
                   "-vf", "fps=30,scale=\(width):\(height):force_original_aspect_ratio=increase,crop=\(width):\(height)",
                   "-c:v", "hevc_videotoolbox", "-b:v", "8M", "-tag:v", "hvc1", "-pix_fmt", "yuv420p", temp.path]
    do { try p.run() } catch { NSLog("VideoWallpaper: %@", "\(error)"); return false }
    p.waitUntilExit()
    guard p.terminationStatus == 0, (try? files.moveItem(at: temp, to: target)) != nil else {
        try? files.removeItem(at: temp)
        return false
    }
    return true
}

// Keeps the list starting at the top of the scroll area.
final class FlippedView: NSView { override var isFlipped: Bool { true } }

final class Delegate: NSObject, NSApplicationDelegate {
    var windows: [NSWindow] = []
    var players: [AVQueuePlayer] = []
    var owners: [ObjectIdentifier: AVQueuePlayer] = [:]
    var videos: [URL] = []
    var lastSizes: [URL: Int] = [:]
    var failed: Set<String> = []
    var converting = false
    var picker: NSWindow?
    let rows = NSStackView()

    func applicationDidFinishLaunching(_ n: Notification) {
        // First run: start the loop with the videos shipped inside the app.
        if loopFolder == defaultFolder, !files.fileExists(atPath: loopFolder.path) {
            try? files.createDirectory(at: loopFolder, withIntermediateDirectories: true)
            for url in Bundle.main.urls(forResourcesWithExtension: "mp4", subdirectory: nil) ?? [] {
                try? files.copyItem(at: url, to: loopFolder.appendingPathComponent(url.lastPathComponent))
            }
        }
        try? files.createDirectory(at: cacheFolder, withIntermediateDirectories: true)
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(build),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        center.addObserver(self, selector: #selector(visibility),
            name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        center.addObserver(self, selector: #selector(next(_:)),
            name: .AVPlayerItemDidPlayToEndTime, object: nil)
        scan()
        if !CommandLine.arguments.contains("--background") { showPicker() }
        Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.scan() }
    }

    // Names of videos the user has unticked.
    var off: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "off") ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: "off") }
    }

    func sources() -> [URL] {
        list(loopFolder).filter { convertible.contains($0.pathExtension.lowercased()) }
    }

    func showPicker() {
        if picker == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 360),
                             styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            w.title = "Video Wallpaper"
            w.isReleasedWhenClosed = false
            rows.orientation = .vertical
            rows.alignment = .leading
            rows.translatesAutoresizingMaskIntoConstraints = false
            let scroll = NSScrollView()
            scroll.hasVerticalScroller = true
            scroll.drawsBackground = false
            let page = FlippedView()
            page.translatesAutoresizingMaskIntoConstraints = false
            page.addSubview(rows)
            scroll.documentView = page
            let buttons = NSStackView(views: [
                NSButton(title: "Add Videos…", target: self, action: #selector(addVideos)),
                NSButton(title: "Change Folder…", target: self, action: #selector(chooseFolder)),
                NSButton(title: "Show Folder", target: self, action: #selector(openFolder)),
                NSButton(title: "Turn Off", target: NSApp, action: #selector(NSApplication.terminate(_:))),
            ])
            for view in [scroll, buttons] as [NSView] {
                view.translatesAutoresizingMaskIntoConstraints = false
                w.contentView!.addSubview(view)
            }
            let c = w.contentView!
            NSLayoutConstraint.activate([
                scroll.topAnchor.constraint(equalTo: c.topAnchor, constant: 14),
                scroll.leadingAnchor.constraint(equalTo: c.leadingAnchor, constant: 14),
                scroll.trailingAnchor.constraint(equalTo: c.trailingAnchor, constant: -14),
                scroll.bottomAnchor.constraint(equalTo: buttons.topAnchor, constant: -12),
                buttons.centerXAnchor.constraint(equalTo: c.centerXAnchor),
                buttons.bottomAnchor.constraint(equalTo: c.bottomAnchor, constant: -14),
                page.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
                rows.topAnchor.constraint(equalTo: page.topAnchor),
                rows.leadingAnchor.constraint(equalTo: page.leadingAnchor),
                rows.bottomAnchor.constraint(equalTo: page.bottomAnchor),
            ])
            w.center()
            picker = w
        }
        refreshPicker()
        NSApp.activate(ignoringOtherApps: true)
        picker?.makeKeyAndOrderFront(nil)
    }

    func refreshPicker() {
        rows.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for source in sources() {
            let box = NSButton(checkboxWithTitle: "", target: self, action: #selector(ticked(_:)))
            box.state = off.contains(source.lastPathComponent) ? .off : .on
            box.identifier = NSUserInterfaceItemIdentifier(source.lastPathComponent)
            let picture = NSImageView()
            picture.image = thumbnail(source)
            picture.widthAnchor.constraint(equalToConstant: 112).isActive = true
            picture.heightAnchor.constraint(equalToConstant: 63).isActive = true
            let name = NSTextField(labelWithString: source.lastPathComponent)
            name.lineBreakMode = .byTruncatingMiddle
            name.widthAnchor.constraint(lessThanOrEqualToConstant: 250).isActive = true
            rows.addArrangedSubview(NSStackView(views: [box, picture, name]))
        }
        if rows.arrangedSubviews.isEmpty {
            rows.addArrangedSubview(NSTextField(labelWithString: "No videos yet. Click Add Videos."))
        }
    }

    func thumbnail(_ url: URL) -> NSImage? {
        if url.pathExtension.lowercased() == "gif" { return NSImage(contentsOf: url) }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 224, height: 126)
        guard let image = try? generator.copyCGImage(at: CMTime(seconds: 1, preferredTimescale: 600), actualTime: nil) else { return nil }
        return NSImage(cgImage: image, size: .zero)
    }

    @objc func ticked(_ box: NSButton) {
        guard let name = box.identifier?.rawValue else { return }
        if box.state == .on { off.remove(name) } else { off.insert(name) }
        scan()
    }

    @objc func addVideos() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = convertible.compactMap { UTType(filenameExtension: $0) }
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            let target = loopFolder.appendingPathComponent(url.lastPathComponent)
            if !files.fileExists(atPath: target.path) { try? files.copyItem(at: url, to: target) }
        }
        scan()
        refreshPicker()
    }

    @objc func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = loopFolder
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        UserDefaults.standard.set(url.path, forKey: "folder")
        scan()
        refreshPicker()
    }

    @objc func openFolder() { NSWorkspace.shared.open(loopFolder) }

    // Opening the app again shows the window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPicker()
        return false
    }

    func scan() {
        var ready: [URL] = []
        var keep: Set<String> = []
        var sizes: [URL: Int] = [:]
        for source in sources() {
            let bytes = size(source)
            sizes[source] = bytes
            guard ffmpeg != nil else {
                if playable.contains(source.pathExtension.lowercased()), !off.contains(source.lastPathComponent) { ready.append(source) }
                continue
            }
            let key = "\(source.lastPathComponent).\(bytes).mp4"
            let target = cacheFolder.appendingPathComponent(key)
            keep.insert(key)
            if files.fileExists(atPath: target.path) {
                if !off.contains(source.lastPathComponent) { ready.append(target) }
            } else if !converting, !failed.contains(key), bytes > 0, lastSizes[source] == bytes {
                // Size unchanged since the last scan, so the file has finished copying.
                start(source, target, key)
            }
        }
        lastSizes = sizes
        for old in list(cacheFolder) where old.pathExtension == "mp4" && old.lastPathComponent != "partial.mp4"
            && !keep.contains(old.lastPathComponent) {
            try? files.removeItem(at: old)
        }
        if ready != videos { videos = ready; build() }
    }

    func start(_ source: URL, _ target: URL, _ key: String) {
        let screen = NSScreen.screens.map { ($0.frame.size, $0.backingScaleFactor) }
            .max { $0.0.width * $0.1 < $1.0.width * $1.1 }
        guard let (points, scale) = screen else { return }
        let width = Int(points.width * scale) / 2 * 2, height = Int(points.height * scale) / 2 * 2
        converting = true
        DispatchQueue.global(qos: .utility).async {
            let ok = convert(source, to: target, width: width, height: height)
            DispatchQueue.main.async {
                self.converting = false
                if !ok { self.failed.insert(key); NSLog("VideoWallpaper: could not convert %@", source.path) }
                self.scan()
            }
        }
    }

    // Re-append each finished clip so the playlist cycles forever.
    @objc func next(_ n: Notification) {
        guard let item = n.object as? AVPlayerItem else { return }
        DispatchQueue.main.async { [self] in
            guard let player = owners.removeValue(forKey: ObjectIdentifier(item)),
                  let url = (item.asset as? AVURLAsset)?.url else { return }
            enqueue(url, on: player)
        }
    }

    func enqueue(_ url: URL, on player: AVQueuePlayer) {
        let item = AVPlayerItem(url: url)
        owners[ObjectIdentifier(item)] = player
        player.insert(item, after: nil)
    }

    // Stop decoding while the desktop on a screen is completely covered.
    @objc func visibility() {
        for (w, player) in zip(windows, players) {
            if w.occlusionState.contains(.visible) { player.play() } else { player.pause() }
        }
    }

    @objc func build() {
        players.forEach { $0.pause() }
        windows.forEach { $0.orderOut(nil) }
        windows = []; players = []; owners = [:]
        if videos.isEmpty { return }
        for screen in NSScreen.screens {
            let w = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
            w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            w.ignoresMouseEvents = true
            w.backgroundColor = .black
            let player = AVQueuePlayer()
            videos.forEach { enqueue($0, on: player) }
            player.isMuted = true
            player.preventsDisplaySleepDuringVideoPlayback = false
            let layer = AVPlayerLayer(player: player)
            layer.videoGravity = .resizeAspectFill
            let view = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
            view.layer = layer
            view.wantsLayer = true
            w.contentView = view
            w.setFrame(screen.frame, display: true)
            w.orderFront(nil)
            player.play()
            windows.append(w); players.append(player)
        }
    }
}

let app = NSApplication.shared
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
