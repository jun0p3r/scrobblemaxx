import Foundation

/// Removes release-edition tags that streaming catalogs add to titles, such as
/// "- Remastered 2011", "(2009 Remaster)", "[Explicit]", or "(Deluxe Edition)" on albums, so the
/// same song scrobbles under one name. Only trailing tags are removed.
public enum TitleCleanup {
    private static let year = #"(?:19|20)\d{2}"#
    private static let remaster = #"(?:Digital(?:ly)? )?Remaster(?:ed)?(?: Version)?"#

    /// Patterns for one trailing tag, case-insensitive. Applied repeatedly, so stacked tags like
    /// "(Remastered) [Explicit]" both go.
    private static let trackPatterns: [String] = [
        #"\s+-\s+(?:\#(year)\s+)?\#(remaster)(?:\s+\#(year))?$"#,
        #"\s*[\(\[](?:\#(year)\s+)?\#(remaster)(?:\s+\#(year))?[\)\]]$"#,
        #"\s*[\(\[](?:Explicit|Clean)[\)\]]$"#,
    ]

    private static let albumPatterns: [String] = trackPatterns + [
        #"\s*[\(\[](?:\#(year)\s+)?(?:Deluxe|Expanded|Anniversary|Super Deluxe)(?: Edition| Version)?(?:\s+\#(year))?[\)\]]$"#,
    ]

    private static let trackRegexes = trackPatterns.compactMap { try? NSRegularExpression(pattern: $0, options: .caseInsensitive) }
    private static let albumRegexes = albumPatterns.compactMap { try? NSRegularExpression(pattern: $0, options: .caseInsensitive) }

    public static func clean(_ track: Track) -> Track {
        var track = track
        track.title = strip(track.title, using: trackRegexes)
        if let album = track.album {
            track.album = strip(album, using: albumRegexes)
        }
        return track
    }

    static func strip(_ text: String, using regexes: [NSRegularExpression]) -> String {
        var result = text
        var changed = true
        while changed {
            changed = false
            for regex in regexes {
                let range = NSRange(result.startIndex..., in: result)
                let stripped = regex.stringByReplacingMatches(in: result, range: range, withTemplate: "")
                // Never strip a title down to nothing.
                if stripped != result, !stripped.trimmingCharacters(in: .whitespaces).isEmpty {
                    result = stripped
                    changed = true
                }
            }
        }
        return result
    }
}
