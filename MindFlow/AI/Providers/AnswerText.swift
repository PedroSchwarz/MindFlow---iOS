import Foundation
import NaturalLanguage

/// Fixes for what the models write despite the prompt, applied to every
/// answer as it streams: LaTeX math, which the app would show as is, and
/// practice links with the phrase where `speak:` belongs.
nonisolated enum AnswerText {
    static func cleaned(_ text: String) -> String {
        repairingSpeakLinks(plainMath(text))
    }

    /// Practice links as the model sometimes writes them, as `[phrase](speak:)`:
    /// - `[walk](walk:)`: a link to a bare word and a colon is never a real
    ///   address.
    /// - `[Kaffee](speak: coffee)`: a translation inside, moved after it.
    /// - `[Kaffee]` and `(speak:)` on separate lines.
    /// - `[phrase](speak:Kaffee)`: the prompt's example word kept as the
    ///   text and the phrase put in the address (Private Cloud Compute).
    static func repairingSpeakLinks(_ text: String) -> String {
        text
            .replacing(/\[phrase\]\(speak:\s*([^()\n]+?)\s*\)/.ignoresCase()) { match in
                let phrase = String(match.output.1)
                return "[\(phrase.removingPercentEncoding ?? phrase)](speak:)"
            }
            .replacing(/\][ \t]*\n?[ \t]*\(speak:/) { _ in "](speak:" }
            .replacing(/\]\((?!speak:)[^()\n\/:@]+:\)/) { _ in "](speak:)" }
            .replacing(/\]\(speak:\s+([^()\n]*?)\s*\)/) { match in
                let note = match.output.1.trimmingCharacters(in: .whitespaces)
                return note.isEmpty ? "](speak:)" : "](speak:) (\(note))"
            }
    }

    /// In a lesson practicing `language`, phrases the model put in brackets
    /// without a link, like `[Ich möchte einen Kaffee] (I'd like a
    /// coffee)`, as practice links. Only text in `language` is linked, so a
    /// placeholder like `[Nome]` stays as it is.
    static func linkingBracketedPhrases(_ text: String, in language: PracticeLanguage) -> String {
        text.replacing(/\[([^\[\]\n]+)\](?![(:])/) { match in
            let phrase = String(match.output.1).trimmingCharacters(in: .whitespaces)
            guard phrase.contains(where: \.isLetter), isWritten(phrase, in: language) else { return String(match.output.0) }
            return "[\(phrase)](speak:)"
        }
    }

    private static func isWritten(_ phrase: String, in language: PracticeLanguage) -> Bool {
        let practiced = NLLanguage(rawValue: String(language.tag.prefix(2)))
        let recognizer = NLLanguageRecognizer()
        // Weighed against the languages lessons explain in.
        recognizer.languageConstraints = Array(Set([practiced, .english, .portuguese, .spanish]))
        recognizer.processString(phrase)
        return recognizer.dominantLanguage == practiced
    }

    // MARK: Math

    /// Math between `\( \)`, `\[ \]` or `$$ $$` as plain text with Unicode
    /// symbols, like the prompt asks for: `\frac{-b \pm \sqrt{b^2-4ac}}{2a}`
    /// becomes `(-b ± √(b²-4ac))/(2a)`. Only delimited math changes, so a
    /// lesson about writing LaTeX in code keeps its examples.
    static func plainMath(_ text: String) -> String {
        text
            .replacing(/\\\[(.+?)\\\]/.dotMatchesNewlines()) { plain(String($0.output.1)) }
            .replacing(/\\\((.+?)\\\)/.dotMatchesNewlines()) { plain(String($0.output.1)) }
            .replacing(/\$\$(.+?)\$\$/.dotMatchesNewlines()) { plain(String($0.output.1)) }
    }

    private static func plain(_ math: String) -> String {
        var text = math
        for command in ["\\frac", "\\dfrac", "\\tfrac"] {
            text = replacing(command, arguments: 2, in: text) { "\(grouped($0[0]))/\(grouped($0[1]))" }
        }
        text = replacing("\\sqrt", arguments: 1, in: text) { "√" + grouped($0[0]) }
        for command in ["\\text", "\\mathrm", "\\mathbf", "\\mathit", "\\textbf", "\\operatorname"] {
            text = replacing(command, arguments: 1, in: text) { $0[0] }
        }
        text = text.replacing(/\\(left|right)(?![A-Za-z])/, with: "")
        text = text.replacing(/\\([A-Za-z]+)/) { match in
            symbols[String(match.output.1)] ?? String(match.output.0)
        }
        text = text.replacing(/\\[,;: !]/, with: " ")
        text = text.replacing(/\^\{([^{}]*)\}|\^(.)/) { match in
            scripted(String(match.output.1 ?? match.output.2 ?? ""), with: superscripts, marker: "^")
        }
        text = text.replacing(/_\{([^{}]*)\}|_(.)/) { match in
            scripted(String(match.output.1 ?? match.output.2 ?? ""), with: subscripts, marker: "_")
        }
        return text
            .replacing(/[{}]/, with: "")
            .replacing(/\ {2,}/, with: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    /// `text` with each `command{…}{…}` replaced, innermost arguments
    /// converted first. Braces nest, so they're matched by counting.
    private static func replacing(
        _ command: String,
        arguments count: Int,
        in text: String,
        with transform: ([String]) -> String
    ) -> String {
        var result = ""
        var rest = Substring(text)
        while let range = rest.range(of: command) {
            let after = rest[range.upperBound...]
            // `\frac` but not `\fraction`.
            if let next = after.first, next.isLetter {
                result += rest[..<range.upperBound]
                rest = after
                continue
            }
            var arguments: [String] = []
            var cursor = after
            while arguments.count < count, case let next = cursor.drop(while: { $0 == " " }),
                  next.first == "{", let close = closingBrace(in: next) {
                arguments.append(plain(String(next[next.index(after: next.startIndex)..<close])))
                cursor = next[next.index(after: close)...]
            }
            result += rest[..<range.lowerBound]
            if arguments.count == count {
                result += transform(arguments)
                rest = cursor
            } else {
                result += rest[range]
                rest = after
            }
        }
        return result + rest
    }

    /// The `}` that closes the `{` `text` starts with.
    private static func closingBrace(in text: Substring) -> Substring.Index? {
        var depth = 0
        for index in text.indices {
            switch text[index] {
            case "{": depth += 1
            case "}":
                depth -= 1
                if depth == 0 { return index }
            default: break
            }
        }
        return nil
    }

    /// A number or a single symbol as is, like `d/t`; anything longer in
    /// parentheses, like `(b+1)/(2a)`, so it reads unambiguously.
    private static func grouped(_ text: String) -> String {
        let text = text.trimmingCharacters(in: .whitespaces)
        return text.count == 1 || Double(text) != nil ? text : "(\(text))"
    }

    private static func scripted(_ text: String, with map: [Character: Character], marker: String) -> String {
        let mapped = text.compactMap { map[$0] }
        if mapped.count == text.count { return String(mapped) }
        return text.count == 1 ? marker + text : "\(marker)(\(text))"
    }

    private static let symbols: [String: String] = [
        "pm": "±", "mp": "∓", "times": "×", "cdot": "·", "div": "÷",
        "le": "≤", "leq": "≤", "ge": "≥", "geq": "≥", "ne": "≠", "neq": "≠", "approx": "≈", "equiv": "≡",
        "infty": "∞", "to": "→", "rightarrow": "→", "Rightarrow": "⇒", "leftarrow": "←", "leftrightarrow": "↔",
        "sum": "Σ", "prod": "∏", "int": "∫", "partial": "∂", "nabla": "∇", "degree": "°", "circ": "°",
        "ldots": "…", "cdots": "⋯", "dots": "…", "quad": " ", "qquad": " ", "in": "∈", "notin": "∉",
        "subset": "⊂", "cup": "∪", "cap": "∩", "forall": "∀", "exists": "∃", "neg": "¬", "angle": "∠",
        "alpha": "α", "beta": "β", "gamma": "γ", "Gamma": "Γ", "delta": "δ", "Delta": "Δ", "epsilon": "ε",
        "varepsilon": "ε", "theta": "θ", "Theta": "Θ", "lambda": "λ", "Lambda": "Λ", "mu": "μ", "pi": "π",
        "Pi": "Π", "rho": "ρ", "sigma": "σ", "Sigma": "Σ", "tau": "τ", "phi": "φ", "varphi": "φ", "Phi": "Φ",
        "omega": "ω", "Omega": "Ω", "eta": "η", "kappa": "κ", "nu": "ν", "xi": "ξ", "chi": "χ", "psi": "ψ",
        "sin": "sin", "cos": "cos", "tan": "tan", "log": "log", "ln": "ln", "lim": "lim", "exp": "exp",
    ]

    private static let superscripts: [Character: Character] = [
        "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
        "+": "⁺", "-": "⁻", "−": "⁻", "=": "⁼", "(": "⁽", ")": "⁾", "n": "ⁿ", "i": "ⁱ", "x": "ˣ", "y": "ʸ",
        "a": "ᵃ", "b": "ᵇ", "c": "ᶜ", "d": "ᵈ", "e": "ᵉ", "k": "ᵏ", "m": "ᵐ", "o": "ᵒ", "p": "ᵖ", "t": "ᵗ",
        "°": "°",
    ]

    private static let subscripts: [Character: Character] = [
        "0": "₀", "1": "₁", "2": "₂", "3": "₃", "4": "₄", "5": "₅", "6": "₆", "7": "₇", "8": "₈", "9": "₉",
        "+": "₊", "-": "₋", "=": "₌", "(": "₍", ")": "₎", "a": "ₐ", "e": "ₑ", "o": "ₒ", "x": "ₓ", "i": "ᵢ",
        "j": "ⱼ", "n": "ₙ", "m": "ₘ", "k": "ₖ", "t": "ₜ", "r": "ᵣ", "s": "ₛ", "p": "ₚ",
    ]
}
