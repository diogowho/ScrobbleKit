import Foundation

enum TrackNameCorrection {
    private static let trackNoisePatterns: [(pattern: String, replacement: String)] = [
        (#"\s*\([^)]*remaster[^)]*\)\s*"#, ""),
        (#"\s*\([^)]*single version[^)]*\)\s*"#, ""),
        (#"\s*\([^)]*album version[^)]*\)\s*"#, ""),
        (#"\s*\([^)]*mono version[^)]*\)\s*"#, ""),
        (#"\s*\([^)]*stereo version[^)]*\)\s*"#, ""),
        (#"\s*\([^)]*original mix[^)]*\)\s*"#, ""),
        (#"\s*\([^)]*original version[^)]*\)\s*"#, ""),
        (#"\s+feat\.?\s+.*"#, ""),
        (#"\s+ft\.?\s+.*"#, ""),
        (#"\s+featuring\s+.*"#, ""),
    ]

    private static let albumNoisePatterns: [(pattern: String, replacement: String)] = [
        (#"\s*\([^)]*deluxe version[^)]*\)\s*"#, ""),
        (#"\s*\([^)]*deluxe edition[^)]*\)\s*"#, ""),
        (#"\s*\([^)]*remaster[^)]*\)\s*"#, ""),
        (#"\s*-\s*ep\s*"#, ""),
        (#"\s*-\s*single\s*"#, ""),
        (#"\s+ep\s*"#, ""),
        (#"\s+single\s*"#, ""),
    ]

    static func cleanTrackName(_ name: String) -> String {
        var cleaned = name
        for (pattern, replacement) in trackNoisePatterns {
            do {
                let regex = try NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
                cleaned = regex.stringByReplacingMatches(in: cleaned, options: [], range: NSRange(location: 0, length: cleaned.count), withTemplate: replacement)
            } catch {
                continue
            }
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func cleanAlbumName(_ name: String) -> String {
        var cleaned = name
        for (pattern, replacement) in albumNoisePatterns {
            do {
                let regex = try NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
                cleaned = regex.stringByReplacingMatches(in: cleaned, options: [], range: NSRange(location: 0, length: cleaned.count), withTemplate: replacement)
            } catch {
                continue
            }
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
