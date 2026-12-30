import AVFoundation
let engine = AVAudioEngine()
engine.inputNode.installTap(onBus: 0, bufferSize: 1024, format: nil) { _, _ in }
try! engine.start()
print("recording"); fflush(stdout)
Thread.sleep(forTimeInterval: Double(CommandLine.arguments.dropFirst().first ?? "2")!)
engine.stop()
