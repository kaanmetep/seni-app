import Foundation

/// Turkish case suffixes for names, following vowel harmony and the buffer consonant.
///   accusative("Ece")  → "Ece'yi"     accusative("Kaan") → "Kaan'ı"
///   accusative("Umut") → "Umut'u"     accusative("Gül")  → "Gül'ü"
///   genitive("Elif")   → "Elif'in"    genitive("Ece")    → "Ece'nin"
public enum TurkishSuffix {
    private static let vowels: Set<Character> = ["a", "ı", "o", "u", "e", "i", "ö", "ü"]

    public static func accusative(_ name: String) -> String {
        suffix(name, buffer: "y", consonantEnding: "")
    }

    /// Possessive: "Elif'in", "Ece'nin", "Kaan'ın", "Umut'un", "Gül'ün".
    public static func genitive(_ name: String) -> String {
        suffix(name, buffer: "n", consonantEnding: "n")
    }

    /// "with": "Ece'yle", "Kaan'la", "Umut'la", "Deniz'le", "Gül'le".
    public static func comitative(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return trimmed }
        let lower = trimmed.lowercased(with: Locale(identifier: "tr"))
        let last = lower.last(where: { vowels.contains($0) }) ?? "a"
        let a = ["a", "ı", "o", "u"].contains(last) ? "a" : "e"
        let endsWithVowel = lower.last.map { vowels.contains($0) } ?? false
        return trimmed + "'" + (endsWithVowel ? "y" : "") + "l" + a
    }

    private static func suffix(_ name: String, buffer: String, consonantEnding: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return trimmed }
        let lower = trimmed.lowercased(with: Locale(identifier: "tr"))
        guard let last = lower.last(where: { vowels.contains($0) }) else { return trimmed + "'ı" + consonantEnding }

        let vowel: Character = switch last {
        case "a", "ı": "ı"
        case "e", "i": "i"
        case "o", "u": "u"
        default: "ü" // ö, ü
        }
        let endsWithVowel = lower.last.map { vowels.contains($0) } ?? false
        return trimmed + "'" + (endsWithVowel ? buffer : "") + String(vowel) + consonantEnding
    }
}
