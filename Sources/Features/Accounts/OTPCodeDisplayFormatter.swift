import Foundation

enum OTPCodeDisplayFormatter {
    static let groupSize = 3

    static func format(_ code: String, grouped: Bool) -> String {
        guard grouped, code.count > groupSize, code.allSatisfy(\.isNumber) else {
            return code
        }

        var groups: [String] = []
        var remaining = Substring(code)
        while remaining.count > groupSize {
            let take = remaining.count - groupSize == 1 ? groupSize + 1 : groupSize
            groups.append(String(remaining.prefix(take)))
            remaining = remaining.dropFirst(take)
        }
        if !remaining.isEmpty {
            groups.append(String(remaining))
        }
        return groups.joined(separator: " ")
    }
}
