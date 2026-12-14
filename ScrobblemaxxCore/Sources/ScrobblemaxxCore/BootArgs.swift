import Foundation

// MARK: - BootArgs

/// Interprets the kernel boot arguments (`kern.bootargs`) that affect Automation permissions.
public enum BootArgs {
    /// `amfi` bit that disables AMFI enforcement (same effect as `amfi_get_out_of_my_way`).
    private static let amfiAllowEverythingBit: UInt64 = 0x80

    /// True when these boot args make macOS deny Automation without prompting.
    ///
    /// On Hackintosh / OpenCore Legacy Patcher setups booted with `amfi_get_out_of_my_way=<nonzero>`
    /// or `amfi=<value with 0x80 set>`, tccd refuses to show the Automation prompt and denies outright.
    public static func suppressesAutomationPrompts(_ bootArgs: String) -> Bool {
        for token in bootArgs.split(whereSeparator: \.isWhitespace) {
            let parts = token.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2, let value = parseNumber(parts[1]) else { continue }
            switch parts[0] {
            case "amfi_get_out_of_my_way" where value != 0:
                return true
            case "amfi" where value & amfiAllowEverythingBit != 0:
                return true
            default:
                continue
            }
        }
        return false
    }

    // MARK: - Parsing

    /// Parses a hex (`0x…`) or decimal unsigned integer; returns nil for anything else.
    private static func parseNumber(_ text: Substring) -> UInt64? {
        if text.hasPrefix("0x") || text.hasPrefix("0X") {
            return UInt64(text.dropFirst(2), radix: 16)
        }
        return UInt64(text, radix: 10)
    }
}
