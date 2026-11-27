import AVFoundation

enum MuxError: LocalizedError {
    case noVideoTrack, noAudioTrack, exportFailed

    var errorDescription: String? {
        switch self {
        case .noVideoTrack: "No video track in the downloaded stream."
        case .noAudioTrack: "No audio track in the downloaded stream."
        case .exportFailed: "Couldn't remux the file."
        }
    }
}

enum Muxer {
    /// Combines a video-only and audio-only file into one MP4 without re-encoding.
    /// Works because YouTube's mp4 video = AVC and m4a audio = AAC, both of which
    /// AVFoundation can passthrough-export.
    static func mux(video videoURL: URL, audio audioURL: URL, title: String) async throws -> URL {
        let videoAsset = AVURLAsset(url: videoURL)
        let audioAsset = AVURLAsset(url: audioURL)
        let comp = AVMutableComposition()

        guard let srcVideo = try await videoAsset.loadTracks(withMediaType: .video).first else {
            throw MuxError.noVideoTrack
        }
        guard let srcAudio = try await audioAsset.loadTracks(withMediaType: .audio).first else {
            throw MuxError.noAudioTrack
        }

        let vDur = try await videoAsset.load(.duration)
        let aDur = try await audioAsset.load(.duration)
        let range = CMTimeRange(start: .zero, duration: min(vDur, aDur))

        if let t = comp.addMutableTrack(withMediaType: .video,
                                        preferredTrackID: kCMPersistentTrackID_Invalid) {
            try t.insertTimeRange(range, of: srcVideo, at: .zero)
            t.preferredTransform = try await srcVideo.load(.preferredTransform)
        }
        if let t = comp.addMutableTrack(withMediaType: .audio,
                                        preferredTrackID: kCMPersistentTrackID_Invalid) {
            try t.insertTimeRange(range, of: srcAudio, at: .zero)
        }

        let safe = title.replacingOccurrences(of: "/", with: "-")
        let out = FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("\(safe).mp4")
        try? FileManager.default.removeItem(at: out)

        guard let export = AVAssetExportSession(asset: comp,
                                                presetName: AVAssetExportPresetPassthrough) else {
            throw MuxError.exportFailed
        }
        try await export.export(to: out, as: .mp4)
        return out
    }
}
