// Pauses playing media while a com.anthropic.* process records, and resumes it afterwards.
// Event-driven: Core Audio listeners only; media-control runs just when dictation starts or stops.
import CoreAudio
import Foundation

let prefix = "com.anthropic."
let queue = DispatchQueue(label: "dictation-pause")
let system = AudioObjectID(kAudioObjectSystemObject)

func log(_ message: String) {
    FileHandle.standardError.write("\(Date().ISO8601Format()) \(message)\n".data(using: .utf8)!)
}

func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
    let wild = selector == kAudioObjectPropertySelectorWildcard
    return .init(mSelector: selector, mScope: wild ? kAudioObjectPropertyScopeWildcard : kAudioObjectPropertyScopeGlobal,
                 mElement: wild ? kAudioObjectPropertyElementWildcard : kAudioObjectPropertyElementMain)
}

func read<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ initial: T) -> T {
    var property = address(selector), value = initial, size = UInt32(MemoryLayout<T>.size)
    _ = withUnsafeMutablePointer(to: &value) { AudioObjectGetPropertyData(object, &property, 0, nil, &size, $0) }
    return value
}

func processObjects() -> [AudioObjectID] {
    var property = address(kAudioHardwarePropertyProcessObjectList), size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(system, &property, 0, nil, &size) == noErr else { return [] }
    var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
    guard AudioObjectGetPropertyData(system, &property, 0, nil, &size, &ids) == noErr else { return [] }
    return Array(ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
}

// MARK: - Now Playing
// Via media-control (ungive/mediaremote-adapter): on macOS 27 commands sent from osascript are silently ignored.

let mediaControl = ["/opt/homebrew/bin/media-control", "/usr/local/bin/media-control"]
    .first { FileManager.default.isExecutableFile(atPath: $0) } ?? "/opt/homebrew/bin/media-control"

@discardableResult
func media(_ command: String) -> Data {
    let process = Process(), pipe = Pipe()
    process.executableURL = URL(fileURLWithPath: mediaControl)
    process.arguments = [command]
    process.standardOutput = pipe
    do { try process.run() } catch { log("media-control: \(error)"); return Data() }
    let timeout = DispatchWorkItem { process.terminate() }
    DispatchQueue.global().asyncAfter(deadline: .now() + 3, execute: timeout)
    let output = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    timeout.cancel()
    if process.terminationStatus != 0 { log("media-control \(command) exited \(process.terminationStatus)") }
    return output
}

/// nil when nothing is Now Playing (media-control prints "null").
func nowPlaying() -> (app: String, playing: Bool)? {
    guard let info = try? JSONSerialization.jsonObject(with: media("get")) as? [String: Any],
          let app = info["bundleIdentifier"] as? String, let playing = info["playing"] as? Bool else { return nil }
    return (app, playing)
}

// MARK: - State

var recording = false
var pausedApp: String?   // set only when this tool paused it
var generation = 0       // a new dictation cancels a pending resume

func dictationStarted() {
    generation += 1
    let now = nowPlaying()
    if let now, now.playing {
        log("mic on: pausing \(now.app)")
        media("pause")
        pausedApp = now.app
    } else {
        log("mic on: nothing playing")
    }
}

func dictationStopped() {
    let mine = generation
    queue.asyncAfter(deadline: .now() + 0.3) {
        guard mine == generation, let app = pausedApp else { return }
        pausedApp = nil
        if let now = nowPlaying(), now.app == app, !now.playing {
            log("mic off: resuming \(app)")
            media("play")
        } else {
            log("mic off: leaving \(app) alone")
        }
    }
}

// MARK: - Core Audio listeners

var watched = Set<AudioObjectID>()

func watch(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ handler: @escaping () -> Void) {
    var property = address(selector)
    let status = AudioObjectAddPropertyListenerBlock(object, &property, queue) { _, _ in handler() }
    if status != noErr { log("listener on \(object) failed: \(status)") }
}

func evaluate() {
    let active = watched.contains { read($0, kAudioProcessPropertyIsRunningInput, UInt32(0)) != 0 }
    guard active != recording else { return }
    recording = active
    active ? dictationStarted() : dictationStopped()
}

var watchedDevices = Set<AudioObjectID>()

/// Listeners are never removed: evaluate() is idempotent, and dead objects stop firing.
func attach() {
    let current = processObjects().filter {
        (read($0, kAudioProcessPropertyBundleID, "" as CFString) as String).hasPrefix(prefix)
    }
    for object in current where !watched.contains(object) {
        watch(object, kAudioObjectPropertySelectorWildcard, evaluate)
    }
    watched = Set(current)
    let input = read(system, kAudioHardwarePropertyDefaultInputDevice, AudioObjectID(0))
    if input != 0, watchedDevices.insert(input).inserted {
        watch(input, kAudioDevicePropertyDeviceIsRunningSomewhere, evaluate)
    }
    evaluate()
}

queue.async {
    watch(system, kAudioHardwarePropertyProcessObjectList, attach)
    watch(system, kAudioHardwarePropertyDefaultInputDevice, attach)
    attach()
    log("watching \(watched.count) \(prefix)* audio processes")
}
dispatchMain()
