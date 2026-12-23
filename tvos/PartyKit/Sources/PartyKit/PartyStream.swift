import AVFoundation
import Observation

/// The party's picture and sound: the host's HLS (MediaMTX's, through the host's proxy), played as live as
/// it comes. The host hands the stream to a new publisher between movies, and MediaMTX starts its HLS
/// afresh then, which AVPlayer may fail on or wait at forever: so a player that has failed, or waited more
/// than a few seconds, is given the stream again.
@MainActor @Observable
public final class PartyStream {
    public enum State: Equatable, Sendable { case connecting, playing, waiting }
    public private(set) var state: State = .connecting
    public let player = AVPlayer()

    private let url: URL
    private var watching: Task<Void, Never>?
    private var since = Date()

    public init(link: PartyLink) {
        url = link.stream
        player.automaticallyWaitsToMinimizeStalling = true
        player.preventsDisplaySleepDuringVideoPlayback = true
        #if os(iOS)
        // a party's sound plays with the ringer switch off, as any video's does
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
    }

    public func start() {
        guard watching == nil else { return }
        load()
        watching = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                self?.check()
            }
        }
    }

    public func stop() {
        watching?.cancel()
        watching = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
    }

    private func load() {
        let item = AVPlayerItem(url: url)
        item.automaticallyPreservesTimeOffsetFromLive = true
        item.configuredTimeOffsetFromLive = CMTime(seconds: 1.5, preferredTimescale: 600) // low-latency HLS: 200 ms parts
        item.preferredForwardBufferDuration = 2
        player.replaceCurrentItem(with: item)
        player.play()
        since = Date()
    }

    private func check() {
        let item = player.currentItem
        let now: State
        if item?.status == .failed {
            now = .waiting
        } else if player.timeControlStatus == .playing {
            now = .playing
        } else {
            now = state == .connecting ? .connecting : .waiting
        }
        if now != state {
            state = now
            since = Date()
        }
        // failed, or not playing for a while: the stream again (a new movie, the host's Wi-Fi back)
        let patience: TimeInterval = item?.status == .failed ? 2 : 6
        if state != .playing, Date().timeIntervalSince(since) > patience {
            load()
        }
    }
}

#if canImport(UIKit)
import SwiftUI
import UIKit

/// AVPlayerLayer in a view: the picture alone, with no transport controls (nothing to seek in a party)
public struct PlayerLayer: UIViewRepresentable {
    let player: AVPlayer

    public init(player: AVPlayer) { self.player = player }

    public final class View: UIView {
        override public static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }

    public func makeUIView(context: Context) -> View {
        let v = View()
        v.playerLayer.player = player
        v.playerLayer.videoGravity = .resizeAspect
        v.backgroundColor = .black
        return v
    }

    public func updateUIView(_ v: View, context: Context) {
        v.playerLayer.player = player
    }
}
#endif
