import Foundation

/// Looks up `key` in Localizable.strings. Keys are the English text, so English needs no file of its own.
func L(_ key: String, _ arguments: CVarArg...) -> String {
    let format = NSLocalizedString(key, comment: "")
    return arguments.isEmpty ? format : String(format: format, arguments: arguments)
}
