// Exit 0 if Skydive is on screen and its audio path uses the microphone, else exit 1.
// Skydive records through the macOS service "replayd", so its own process does not show as a microphone user.
import CoreAudio
import CoreGraphics
import Foundation

func address(_ s: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
    .init(mSelector: s, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
}
let system = AudioObjectID(kAudioObjectSystemObject)
var list = address(kAudioHardwarePropertyProcessObjectList), bytes: UInt32 = 0
AudioObjectGetPropertyDataSize(system, &list, 0, nil, &bytes)
var ids = [AudioObjectID](repeating: 0, count: Int(bytes) / MemoryLayout<AudioObjectID>.size)
AudioObjectGetPropertyData(system, &list, 0, nil, &bytes, &ids)

let recording = ids.contains { id in
    var running: UInt32 = 0, size = UInt32(4), input = address(kAudioProcessPropertyIsRunningInput)
    AudioObjectGetPropertyData(id, &input, 0, nil, &size, &running)
    var name: Unmanaged<CFString>?, nameSize = UInt32(8), bundle = address(kAudioProcessPropertyBundleID)
    AudioObjectGetPropertyData(id, &bundle, 0, nil, &nameSize, &name)
    let bundleID = name?.takeRetainedValue() as String? ?? ""
    return running == 1 && (bundleID == "com.apple.replayd" || bundleID.hasPrefix("com.openai.sky.dive"))
}
let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
let visible = windows.contains { ($0["kCGWindowOwnerName"] as? String) == "Skydive" && ($0["kCGWindowLayer"] as? Int ?? 0) > 0 }
exit(recording && visible ? 0 : 1)
