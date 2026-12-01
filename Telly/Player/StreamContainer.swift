import Foundation

/// A best-effort container label from the stream URL's shape — libVLC does not
/// expose the demuxer it picked, and for IPTV the extension is reliable enough
/// (`.m3u8` HLS, `.ts` MPEG-TS, `.mp4`, `.mkv`). Pure; unknown shapes yield nil.
enum StreamContainer {
    private static let byExtension: [String: String] = [
        "m3u8": "HLS", "ts": "MPEG-TS", "mp4": "MP4", "mkv": "Matroska", "avi": "AVI",
        "mpd": "DASH", "flv": "FLV", "mov": "QuickTime", "webm": "WebM",
    ]

    static func guess(_ url: String) -> String? {
        guard let path = URLComponents(string: url)?.path else { return nil }
        let ext = path.split(separator: ".").last.map { $0.lowercased() } ?? ""
        return path.contains(".") ? byExtension[ext] : nil
    }
}
