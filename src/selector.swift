// Floating selector. Display only: the Karabiner rule decides what a press does.
// Usage: dji-selector            show the window, then exit
//        dji-selector --render D write one PNG for each phase to folder D (for the docs)
import AppKit

struct Config: Decodable { var safe_ms = 600.0, slot_ms = 2000.0 }
let configURL = URL(fileURLWithPath: NSHomeDirectory() + "/.config/karabiner/dji-selector/config.json")
let config = (try? JSONDecoder().decode(Config.self, from: Data(contentsOf: configURL))) ?? Config()
let ready = config.safe_ms / 1000, swap = ready + config.slot_ms / 1000, end = swap + config.slot_ms / 1000
let t0 = Date()

func firstPath(_ paths: [String]) -> String { paths.first { FileManager.default.fileExists(atPath: $0) } ?? paths[0] }

final class Tile: NSView {
    init(_ path: String, _ name: String, x: CGFloat) {
        super.init(frame: NSRect(x: x, y: 14, width: 120, height: 122))
        wantsLayer = true; layer?.cornerRadius = 18; layer?.borderWidth = 3
        let icon = NSImageView(frame: NSRect(x: 24, y: 38, width: 72, height: 72))
        icon.image = NSWorkspace.shared.icon(forFile: path)
        icon.imageScaling = .scaleProportionallyUpOrDown
        let label = NSTextField(labelWithString: name)
        label.alignment = .center; label.font = .systemFont(ofSize: 14, weight: .semibold)
        label.frame = NSRect(x: 0, y: 11, width: 120, height: 20)
        addSubview(icon); addSubview(label); lit(false)
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    func lit(_ on: Bool) {
        alphaValue = on ? 1 : 0.35
        layer?.borderColor = on ? NSColor.controlAccentColor.cgColor : NSColor.clear.cgColor
        layer?.backgroundColor = on ? NSColor.controlAccentColor.withAlphaComponent(0.2).cgColor : NSColor.clear.cgColor
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let size = NSSize(width: 276, height: 150)
let bg = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
bg.material = .hudWindow; bg.state = .active; bg.wantsLayer = true
bg.layer?.cornerRadius = 26; bg.layer?.masksToBounds = true
let sky = Tile(firstPath(["/Applications/ChatGPT.app/Contents/Resources/Skydive.app",
                          NSHomeDirectory() + "/.codex/skydive/Skydive.app"]), "Skydive", x: 14)
let flow = Tile("/Applications/Wispr Flow.app", "Wispr Flow", x: 142)
bg.addSubview(sky); bg.addSubview(flow)

guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { exit(1) }
let v = screen.visibleFrame
let panel = NSPanel(contentRect: NSRect(x: v.midX - size.width / 2, y: v.minY + 120, width: size.width, height: size.height),
                    styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
panel.level = .statusBar; panel.isOpaque = false; panel.backgroundColor = .clear
panel.hasShadow = true; panel.ignoresMouseEvents = true; panel.hidesOnDeactivate = false
panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
panel.contentView = bg

if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--render" {
    for (name, s, f) in [("wait", false, false), ("skydive", true, false), ("flow", false, true)] {
        sky.lit(s); flow.lit(f)
        guard let rep = bg.bitmapImageRepForCachingDisplay(in: bg.bounds) else { exit(1) }
        bg.cacheDisplay(in: bg.bounds, to: rep)
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[2] + "/\(name).png"))
    }
    exit(0)
}

panel.orderFrontRegardless()
Timer.scheduledTimer(withTimeInterval: 0.02, repeats: true) { _ in
    let t = Date().timeIntervalSince(t0)
    if t >= end { exit(0) }
    sky.lit(t >= ready && t < swap); flow.lit(t >= swap)
}
app.run()
