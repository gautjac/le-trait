import Foundation

/// Tiny localization helper. Keys resolve against Localizable.strings (fr / en),
/// falling back to the French value baked in here so the UI is never blank.
func L(_ key: String, _ fallbackFR: String) -> String {
    let s = NSLocalizedString(key, tableName: nil, bundle: .main, value: fallbackFR, comment: "")
    return s
}
