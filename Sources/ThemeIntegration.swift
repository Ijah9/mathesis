import Foundation

// Phase 1 — OmniKit theming integration.
// The game never hardcodes a palette: it binds to the active ThemeDefinition
// (via ThemeEngine / BuiltinThemes) and exposes the roles the UI will use.

struct MathGameTheme {
    let definition: ThemeDefinition

    init(definition: ThemeDefinition) {
        self.definition = definition
    }

    /// Boot against the shared engine's current theme.
    static func boot() -> MathGameTheme {
        MathGameTheme(definition: ThemeEngine.shared.current)
    }

    var bgHex: String { definition.hex(ThemeRole.bg) ?? "" }
    var textHex: String { definition.hex(ThemeRole.text) ?? "" }
    var accentHex: String { definition.hex(ThemeRole.accent) ?? "" }
    var dimHex: String { definition.hex(ThemeRole.dim) ?? "" }

    func validate() -> [ThemeIssue] { definition.validate() }

    static func isValid(_ theme: ThemeDefinition) -> Bool {
        !theme.validate().contains { $0.severity == .error }
    }
}
