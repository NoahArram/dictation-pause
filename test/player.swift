import AVFoundation
import Cocoa
import MediaPlayer

let rate = 44100.0
let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(rate))!
buffer.frameLength = buffer.frameCapacity
for i in 0..<Int(rate) { buffer.floatChannelData![0][i] = 0.002 * sin(Float(i) * 2 * .pi * 440 / Float(rate)) }
let engine = AVAudioEngine(), node = AVAudioPlayerNode()
engine.attach(node)
engine.connect(node, to: engine.mainMixerNode, format: format)
try! engine.start()
node.scheduleBuffer(buffer, at: nil, options: .loops)

func set(_ playing: Bool) {
    playing ? node.play() : node.pause()
    let center = MPNowPlayingInfoCenter.default()
    center.nowPlayingInfo = [MPMediaItemPropertyTitle: "dictation-pause test",
                             MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0]
    center.playbackState = playing ? .playing : .paused
    print(playing ? "PLAY" : "PAUSE"); fflush(stdout)
}
let commands = MPRemoteCommandCenter.shared()
commands.playCommand.addTarget { _ in set(true); return .success }
commands.pauseCommand.addTarget { _ in set(false); return .success }
commands.togglePlayPauseCommand.addTarget { _ in set(node.isPlaying == false); return .success }
signal(SIGUSR1, SIG_IGN); signal(SIGUSR2, SIG_IGN)
let play = DispatchSource.makeSignalSource(signal: SIGUSR1, queue: .main)
let pause = DispatchSource.makeSignalSource(signal: SIGUSR2, queue: .main)
play.setEventHandler { set(true) }; pause.setEventHandler { set(false) }
play.resume(); pause.resume()
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
set(true)
app.run()
