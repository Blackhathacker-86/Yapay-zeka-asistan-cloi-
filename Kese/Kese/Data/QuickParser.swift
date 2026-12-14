import Foundation

/// Turns free text like "250 market", "migros 1.250,50", "dün 90 kahve" or "+52000 maaş"
/// into an amount, a kind, a category, a date and a note.
struct QuickParseResult {
    var amount: Double?
    var kind: EntryKind = .expense
    var category: EntryCategory?
    var note: String = ""
    var date: Date?
}

enum QuickParser {
    private static let currencyWords: Set<String> = ["tl", "₺", "try", "lira", "$", "€", "usd", "eur"]
    private static let incomeWords: Set<String> = ["maaş", "gelir", "prim", "ikramiye", "harçlık", "kira geliri", "burs", "avans"]

    static func parse(_ text: String, categories: [EntryCategory], now: Date = .now) -> QuickParseResult {
        var result = QuickParseResult()
        var working = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !working.isEmpty else { return result }

        if working.hasPrefix("+") {
            result.kind = .income
            working.removeFirst()
        }

        var tokens = working.split(whereSeparator: { $0.isWhitespace }).map(String.init)

        // Amount: the first token that reads as a number.
        if let index = tokens.firstIndex(where: { parseNumber($0) != nil }) {
            result.amount = parseNumber(tokens[index])
            tokens.remove(at: index)
        }

        // Date words.
        tokens.removeAll { token in
            switch TextNormalizer.normalize(token) {
            case "bugün":
                result.date = now
                return true
            case "dün":
                result.date = now.adding(days: -1)
                return true
            case "evvelsi", "önceki":
                result.date = now.adding(days: -2)
                return true
            default:
                return false
            }
        }

        // Leftover currency words ("250 tl market").
        tokens.removeAll { currencyWords.contains(TextNormalizer.normalize($0)) }

        let normalized = tokens.map(TextNormalizer.normalize)
        let fullText = normalized.joined(separator: " ")

        if incomeWords.contains(where: { fullText.contains($0) }) {
            result.kind = .income
        }

        var noteTokens = tokens
        if result.kind == .expense {
            outer: for (index, token) in normalized.enumerated() where !token.isEmpty {
                for category in categories {
                    let name = TextNormalizer.normalize(category.name)
                    if token == name {
                        result.category = category
                        noteTokens.remove(at: index) // "250 market" → no note needed
                        break outer
                    }
                    if category.keywordList.contains(token) || (token.count >= 3 && name.hasPrefix(token)) {
                        result.category = category // keep brand names ("migros") as the note
                        break outer
                    }
                }
            }
            // Multi-word keywords such as "türk telekom".
            if result.category == nil {
                result.category = categories.first { category in
                    category.keywordList.contains { $0.contains(" ") && fullText.contains($0) }
                }
            }
        }

        result.note = noteTokens.joined(separator: " ").capitalizedFirst
        return result
    }

    /// Reads "250", "250,50", "1.250,50", "1,250.50", "1250.5", "250tl", "₺250".
    static func parseNumber(_ raw: String) -> Double? {
        var text = raw.lowercased().trimmingCharacters(in: .whitespaces)
        for word in ["tl", "₺", "try", "lira"] {
            text = text.replacingOccurrences(of: word, with: "")
        }
        text = text.replacingOccurrences(of: " ", with: "")
        guard !text.isEmpty,
              text.contains(where: { $0.isASCII && $0.isNumber }),
              text.allSatisfy({ ($0.isASCII && $0.isNumber) || $0 == "." || $0 == "," })
        else { return nil }

        let lastComma = text.lastIndex(of: ",")
        let lastDot = text.lastIndex(of: ".")
        let normalized: String

        if let comma = lastComma, let dot = lastDot {
            if comma > dot {
                // 1.250,50
                normalized = text.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                // 1,250.50
                normalized = text.replacingOccurrences(of: ",", with: "")
            }
        } else if lastComma != nil {
            let parts = text.split(separator: ",", omittingEmptySubsequences: false)
            if parts.count == 2, parts[1].count <= 2 {
                normalized = text.replacingOccurrences(of: ",", with: ".")   // 250,5
            } else {
                normalized = text.replacingOccurrences(of: ",", with: "")    // 1,250
            }
        } else if lastDot != nil {
            let parts = text.split(separator: ".", omittingEmptySubsequences: false)
            if parts.count == 2, parts[1].count <= 2 {
                normalized = text                                             // 250.5
            } else {
                normalized = text.replacingOccurrences(of: ".", with: "")    // 1.250 / 1.250.000
            }
        } else {
            normalized = text
        }

        guard let value = Double(normalized), value.isFinite, value >= 0 else { return nil }
        return value
    }
}
