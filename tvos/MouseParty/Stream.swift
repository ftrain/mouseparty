import AVFoundation
import Observation
import PartyKit

/// The party's picture and sound: the host's HLS (MediaMTX's, through the host's proxy), played as live as
/// it comes. The host hands the stream to a new publisher between movies, and MediaMTX starts its HLS
/// afresh then, which AVPlayer may fail on or wait at forever: so a player that has failed, or waited more
/// than a few seconds, is given the stream again.
@MainActor @Observable
final class Stream {
    enum State: Equatable { case connecting, playing, waiting }
    private(set) var state: State = .connecting
    let player = AVPlayer()

    private let url: URL
    private var watching: Task<Void, Never>?
    private var since = Date()

    init(link: PartyLink) {
        url = link.stream
        player.automaticallyWaitsToMinimizeStalling = true
        player.preventsDisplaySleepDuringVideoPlayback = true
    }

    func start() {
        guard watching == nil else { return }
        load()
        watching = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                self?.check()
            }
        }
    }

    func stop() {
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
