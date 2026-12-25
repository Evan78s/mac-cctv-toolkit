import SwiftUI
import AVFoundation

// MARK: - AVPlayer 播放器（用 NSViewRepresentable 包装）
struct PlayerView: NSViewRepresentable {
    let url: String
    let isPlaying: Bool

    func makeNSView(context: Context) -> PlayerContainerView {
        PlayerContainerView()
    }

    func updateNSView(_ view: PlayerContainerView, context: Context) {
        view.update(url: url, isPlaying: isPlaying)
    }

    static func dismantleNSView(_ view: PlayerContainerView, coordinator: ()) {
        view.teardown()
    }
}

final class PlayerContainerView: NSView {
    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private var loadedURL: String?

    func update(url: String, isPlaying: Bool) {
        guard !url.isEmpty, let mediaURL = URL(string: url) else { return }

        if loadedURL != url {
            loadedURL = url
            let player = AVPlayer(url: mediaURL)
            let layer = AVPlayerLayer(player: player)
            layer.videoGravity = .resizeAspect
            layer.frame = bounds

            wantsLayer = true
            self.layer = layer
            self.player = player
            self.playerLayer = layer

            player.play()
        }

        if isPlaying {
            if player?.rate == 0 { player?.play() }
        } else {
            if player?.rate != 0 { player?.pause() }
        }
    }

    func teardown() {
        player?.pause()
        player = nil
        playerLayer = nil
        loadedURL = nil
    }

    override func layout() {
        super.layout()
        playerLayer?.frame = bounds
    }
}
