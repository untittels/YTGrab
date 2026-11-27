import Foundation
import YouTubeKit

@MainActor
final class Downloader: ObservableObject {
    enum Quality: String, CaseIterable, Identifiable {
        case fast = "Fast (≤720p)"
        case best = "Best (up to 1080p)"
        var id: String { rawValue }
    }

    enum Phase: Equatable {
        case idle, fetching
        case downloading(label: String, progress: Double)
        case muxing
        case done(URL), failed(String)
    }

    @Published var phase: Phase = .idle

    func grab(from text: String, quality: Quality) async {
        phase = .fetching
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            phase = .failed("That's not a valid URL."); return
        }

        do {
            let yt = YouTube(url: url)
            let streams = try await yt.streams
            let title = (try? await yt.metadata)?.title ?? "video"

            switch quality {
            case .fast: try await grabProgressive(streams, title: title)
            case .best: try await grabBest(streams, title: title)
            }
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    // MARK: - Fast: single progressive file (video + audio already combined)
    private func grabProgressive(_ streams: [Stream], title: String) async throws {
        let candidates = streams.filter { $0.includesVideoTrack && $0.includesAudioTrack }
        guard let stream = candidates.max(by: {
            ($0.videoResolution ?? 0) < ($1.videoResolution ?? 0)
        }) else {
            phase = .failed("No progressive stream available — try Best."); return
        }

        let dest = docs("\(safe(title)).mp4")
        phase = .downloading(label: "Downloading", progress: 0)
        let file = try await FileDownloader().download(from: stream.url, to: dest) { p in
            Task { @MainActor in self.phase = .downloading(label: "Downloading", progress: p) }
        }
        phase = .done(file)
    }

    // MARK: - Best: separate AVC video + AAC audio, then native remux
    private func grabBest(_ streams: [Stream], title: String) async throws {
        let videoStreams = streams.filter {
            $0.includesVideoTrack && !$0.includesAudioTrack && $0.fileExtension == .mp4
        }
        let audioStreams = streams.filter {
            !$0.includesVideoTrack && $0.includesAudioTrack && $0.fileExtension == .m4a
        }

        guard let video = videoStreams.max(by: {
                  ($0.videoResolution ?? 0) < ($1.videoResolution ?? 0)
              }),
              let audio = audioStreams.max(by: {
                  ($0.bitrate ?? 0) < ($1.bitrate ?? 0)
              }) else {
            // No AVC/AAC pair (likely VP9/AV1-only). Fall back so there's still a file.
            try await grabProgressive(streams, title: title); return
        }

        let vTmp = tmp("v.mp4")
        let aTmp = tmp("a.m4a")

        phase = .downloading(label: "Video", progress: 0)
        _ = try await FileDownloader().download(from: video.url, to: vTmp) { p in
            Task { @MainActor in self.phase = .downloading(label: "Video", progress: p) }
        }

        phase = .downloading(label: "Audio", progress: 0)
        _ = try await FileDownloader().download(from: audio.url, to: aTmp) { p in
            Task { @MainActor in self.phase = .downloading(label: "Audio", progress: p) }
        }

        phase = .muxing
        let out = try await Muxer.mux(video: vTmp, audio: aTmp, title: title)

        try? FileManager.default.removeItem(at: vTmp)
        try? FileManager.default.removeItem(at: aTmp)
        phase = .done(out)
    }

    // MARK: - Paths
    private func safe(_ s: String) -> String { s.replacingOccurrences(of: "/", with: "-") }

    private func docs(_ name: String) -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(name)
    }

    private func tmp(_ name: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(name)
    }
}
