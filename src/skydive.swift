// Starts or stops voice in Skydive for the DJI Mic button.
// Modes: start (default), press, grant, status.
// The state comes from Skydive's own buttons: "Speak to Skydive" = off, "Mute microphone" = on.
// All input goes only to the Skydive process.
import AppKit
import ApplicationServices
let bid = "com.openai.sky.dive"
let mode = CommandLine.arguments.dropFirst().first ?? "start"
let logURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/karabiner/dji-selector/skydive.log")
func done(_ s: String) -> Never {
    let old = ((try? String(contentsOf: logURL, encoding: .utf8)) ?? "").split(separator: "\n").suffix(100)
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm:ss"
    let text = (old.map(String.init) + ["\(f.string(from: Date())) \(mode): \(s)"]).joined(separator: "\n") + "\n"
    try? text.write(to: logURL, atomically: true, encoding: .utf8)
    exit(0)
}
func nap(_ s: Double) { RunLoop.current.run(until: Date().addingTimeInterval(s)) }
func pid() -> pid_t? { NSRunningApplication.runningApplications(withBundleIdentifier: bid).first?.processIdentifier }
func get(_ e: AXUIElement, _ k: String) -> CFTypeRef? {
    var v: CFTypeRef?
    return AXUIElementCopyAttributeValue(e, k as CFString, &v) == .success ? v : nil
}
enum Voice { case on, off(AXUIElement), muted(AXUIElement), unknown }
var labels: [String] = []
func state() -> Voice {
    labels = []
    guard let p = pid() else { return .unknown }
    var result = Voice.unknown
    func walk(_ e: AXUIElement, _ depth: Int) {
        if depth > 25 { return }
        if (get(e, "AXRole") as? String ?? "").contains("Button") {
            let t = ["AXTitle", "AXDescription", "AXHelp"].compactMap { get(e, $0) as? String }.joined(separator: " ").lowercased()
            labels.append(t)
            if t.contains("unmute") { result = .muted(e) }
            else if t.contains("mute microphone") { result = .on }
            else if t.contains("speak to skydive") { result = .off(e) }
        }
        for c in get(e, "AXChildren") as? [AXUIElement] ?? [] { walk(c, depth + 1) }
    }
    walk(AXUIElementCreateApplication(p), 0)
    return result
}
func isOn() -> Bool { if case .on = state() { return true }; return false }
func waitFor(_ seconds: Double, _ test: () -> Bool) -> Bool {
    let end = Date().addingTimeInterval(seconds)
    while Date() < end { if test() { return true }; nap(0.1) }
    return test()
}

if mode == "status" { done(AXIsProcessTrusted() ? "permission is on" : "permission is off") }
let trusted = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
if mode == "grant" { done(waitFor(280) { AXIsProcessTrusted() } ? "permission is on" : "no permission after 280 s") }

func sh(_ path: String, _ args: [String]) { let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = args; try? p.run() }
let dir = NSHomeDirectory() + "/.config/karabiner/dji-selector"
let flag = dir + "/session"   // exists from a Skydive choice until the next stop
func micOn() -> Bool {
    let p = Process(); p.executableURL = URL(fileURLWithPath: dir + "/skydive-listening")
    p.standardOutput = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return false }
    p.waitUntilExit(); return p.terminationStatus == 0
}
if mode == "press" {   // first DJI press while Skydive is or was in use
    let had = FileManager.default.fileExists(atPath: flag)
    try? FileManager.default.removeItem(atPath: flag)
    // During a conversation Skydive can hide "Mute microphone", so the microphone decides first.
    let s = state()
    var active = micOn()
    if !active && had { if case .off = s {} else { active = pid() != nil } }
    guard trusted, active, let p = pid() else { sh(dir + "/dji-selector", []); done("voice is off: showed the selector; trusted \(trusted)") }
    sh("/Applications/Karabiner-Elements.app/Contents/Helpers/karabiner_cli", ["--set-variables", "{\"dji_open\":0}"])
    let before = labels
    var stop: AXUIElement?
    func walk(_ e: AXUIElement, _ d: Int) {
        if d > 25 || stop != nil { return }
        if (get(e, "AXRole") as? String ?? "").contains("Button") {
            let t = ["AXTitle", "AXDescription", "AXHelp"].compactMap { get(e, $0) as? String }.joined(separator: " ").lowercased()
            if t.contains("stop skydive") { stop = e; return }
        }
        for c in get(e, "AXChildren") as? [AXUIElement] ?? [] { walk(c, d + 1) }
    }
    walk(AXUIElementCreateApplication(p), 0)
    if let b = stop {
        AXUIElementPerformAction(b, "AXPress" as CFString)
        if waitFor(2.5, { !micOn() }) { done("stopped with the button; buttons before: \(before)") }
    }
    for down in [true, false] {   // Shift+Command+Period, sent to Skydive only
        let e = CGEvent(keyboardEventSource: nil, virtualKey: 47, keyDown: down); e?.flags = [.maskCommand, .maskShift]; e?.postToPid(p)
    }
    done(waitFor(3, { !micOn() }) ? "stopped with the shortcut; buttons before: \(before)" : "STILL ON; buttons before: \(before)")
}

FileManager.default.createFile(atPath: flag, contents: nil)
if trusted && (isOn() || micOn()) { done("already listening") }
let cfg = NSWorkspace.OpenConfiguration(); cfg.activates = false
NSWorkspace.shared.open(URL(string: "codex://skydive")!, configuration: cfg)
if !trusted { nap(1); done("no Accessibility permission: opened without voice") }
let limit = Date().addingTimeInterval(15)
var presses = 0
while Date() < limit {
    // Skydive can start to listen by itself. Press only if the "off" state stays for 0.6 s.
    let quiet = !waitFor(0.6) { if case .on = state() { return true }; return false }
    if !quiet { done("listening after \(presses) press(es)") }
    switch state() {
    case .off(let b), .muted(let b):
        if presses == 3 { done("voice did not start after 3 presses; buttons: \(labels)") }
        presses += 1
        AXUIElementPerformAction(b, "AXPress" as CFString)
        if waitFor(2.5, isOn) { done("listening after \(presses) press(es)") }
    default: nap(0.1)
    }
}
done("no usable button after 15 s; buttons: \(labels)")
