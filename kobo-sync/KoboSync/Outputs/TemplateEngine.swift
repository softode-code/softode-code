import Foundation

/// A minimal, dependency-free template engine implementing a Mustache-like
/// subset, tailored for generating Markdown:
///
/// - `{{name}}` — variable substitution; dot paths supported (`{{book.title}}`)
/// - `{{#items}}…{{/items}}` — section: repeats for arrays of dictionaries,
///   renders once for truthy scalars (non-empty string, true, non-zero)
/// - `{{^items}}…{{/items}}` — inverted section: renders when falsy/empty
/// - `{{! comment }}` — dropped from output
///
/// Deliberate difference from real Mustache: values are **never HTML-escaped**
/// — the output is Markdown, and `&quot;` in the middle of a highlight would
/// be a bug, not a feature.
enum TemplateEngine {

    enum TemplateError: Error {
        case mismatchedSection
    }

    private indirect enum Node {
        case text(String)
        case variable(String)
        case section(name: String, inverted: Bool, children: [Node])
    }

    private enum Token {
        case text(String)
        case tag(String)
    }

    // MARK: - Public

    static func render(_ template: String, context: [String: Any]) -> String {
        let nodes: [Node]
        do {
            nodes = try parse(template)
        } catch {
            // A malformed template renders as-is rather than crashing a sync.
            return template
        }
        var output = ""
        renderNodes(nodes, stack: [context], into: &output)
        // Section tags on their own lines leave newline runs behind; tidy them.
        return output.replacingOccurrences(
            of: "\n{3,}", with: "\n\n", options: .regularExpression)
    }

    /// Validates a template, throwing on mismatched sections (used by the
    /// template editor to surface errors live).
    static func validate(_ template: String) throws {
        _ = try parse(template)
    }

    // MARK: - Parsing

    private static func tokenize(_ template: String) -> [Token] {
        var tokens: [Token] = []
        var rest = Substring(template)
        while let open = rest.range(of: "{{") {
            if open.lowerBound > rest.startIndex {
                tokens.append(.text(String(rest[rest.startIndex..<open.lowerBound])))
            }
            guard let close = rest.range(of: "}}", range: open.upperBound..<rest.endIndex) else {
                tokens.append(.text(String(rest[open.lowerBound...])))
                return tokens
            }
            let inner = String(rest[open.upperBound..<close.lowerBound])
                .trimmingCharacters(in: .whitespaces)
            tokens.append(.tag(inner))
            rest = rest[close.upperBound...]
        }
        if !rest.isEmpty { tokens.append(.text(String(rest))) }
        return tokens
    }

    private static func parse(_ template: String) throws -> [Node] {
        // Frame 0 is the document root; frames above it are open sections.
        var stack: [(name: String, inverted: Bool, nodes: [Node])] = [("", false, [])]

        for token in tokenize(template) {
            switch token {
            case .text(let text):
                stack[stack.count - 1].nodes.append(.text(text))
            case .tag(let raw):
                if raw.hasPrefix("#") {
                    stack.append((name(of: raw), false, []))
                } else if raw.hasPrefix("^") {
                    stack.append((name(of: raw), true, []))
                } else if raw.hasPrefix("/") {
                    let frame = stack.removeLast()
                    guard !stack.isEmpty, frame.name == name(of: raw) else {
                        throw TemplateError.mismatchedSection
                    }
                    stack[stack.count - 1].nodes.append(
                        .section(name: frame.name, inverted: frame.inverted,
                                 children: frame.nodes))
                } else if raw.hasPrefix("!") {
                    continue // comment
                } else {
                    stack[stack.count - 1].nodes.append(.variable(raw))
                }
            }
        }
        guard stack.count == 1 else { throw TemplateError.mismatchedSection }
        return stack[0].nodes
    }

    private static func name(of tag: String) -> String {
        String(tag.dropFirst()).trimmingCharacters(in: .whitespaces)
    }

    // MARK: - Rendering

    private static func renderNodes(
        _ nodes: [Node], stack: [[String: Any]], into output: inout String
    ) {
        for node in nodes {
            switch node {
            case .text(let text):
                output += text

            case .variable(let path):
                if let value = lookup(path, in: stack) {
                    output += stringify(value)
                }

            case .section(let name, let inverted, let children):
                let value = lookup(name, in: stack)
                if inverted {
                    if !isTruthy(value) {
                        renderNodes(children, stack: stack, into: &output)
                    }
                } else if let items = value as? [[String: Any]] {
                    for item in items {
                        renderNodes(children, stack: stack + [item], into: &output)
                    }
                } else if let items = value as? [Any] {
                    for item in items {
                        renderNodes(children, stack: stack + [[".": item]], into: &output)
                    }
                } else if isTruthy(value) {
                    renderNodes(children, stack: stack, into: &output)
                }
            }
        }
    }

    /// Walks the context stack from innermost scope outwards, then follows
    /// dot paths into nested dictionaries.
    private static func lookup(_ path: String, in stack: [[String: Any]]) -> Any? {
        let components = path.split(separator: ".").map(String.init)
        guard let first = components.first else { return nil }

        for scope in stack.reversed() {
            guard var value = scope[first] else { continue }
            for component in components.dropFirst() {
                guard let dict = value as? [String: Any],
                      let next = dict[component] else { return nil }
                value = next
            }
            return value
        }
        return nil
    }

    private static func isTruthy(_ value: Any?) -> Bool {
        switch value {
        case nil, is NSNull:
            return false
        case let bool as Bool:
            return bool
        case let string as String:
            return !string.isEmpty
        case let array as [Any]:
            return !array.isEmpty
        case let int as Int:
            return int != 0
        default:
            return true
        }
    }

    private static func stringify(_ value: Any) -> String {
        switch value {
        case let string as String:
            return string
        case let bool as Bool:
            return bool ? "true" : "false"
        case let int as Int:
            return String(int)
        case let double as Double:
            return double == double.rounded()
                ? String(Int(double)) : String(double)
        default:
            return "\(value)"
        }
    }
}
