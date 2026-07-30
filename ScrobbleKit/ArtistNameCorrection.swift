import Foundation

enum ArtistNameCorrection {
    static func getPrimaryArtist(from credit: String) -> String {
        // Check for & separator
        if let ampRange = credit.range(of: " & ", options: .literal) {
            let beforeAmp = String(credit[..<ampRange.lowerBound])
            // Handle commas before &
            if let commaRange = beforeAmp.range(of: ", ", options: .literal) {
                return String(beforeAmp[..<commaRange.lowerBound])
            }
            return beforeAmp
        } else if let ampRange = credit.range(of: "&", options: .literal) {
            return String(credit[..<ampRange.lowerBound])
        }

        if let commaRange = credit.range(of: ", ", options: .literal) {
            return String(credit[..<commaRange.lowerBound])
        } else if let commaRange = credit.range(of: ",", options: .literal) {
            return String(credit[..<commaRange.lowerBound])
        }

        // Return original string if no separators found
        return credit
    }
}
