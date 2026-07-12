import Foundation

/// The bundled Obsidian note template. Users can edit it in Settings; this is
/// the "Reset to default" source of truth.
///
/// Available variables:
/// - `{{book.title}}`, `{{book.titleYaml}}` (quote-escaped), `{{book.author}}`,
///   `{{book.highlightCount}}`
/// - `{{syncDate}}` — today, `yyyy-MM-dd`
/// - `{{#highlights}}…{{/highlights}}` with `{{text}}`, `{{note}}`,
///   `{{location}}` ("42%"), `{{date}}`, `{{colorName}}`, `{{meta}}`
///   (pre-joined "42% · Jun 21, 2026")
///
/// The `kobo-sync:start/end` comment markers delimit the managed region: on
/// re-sync only the block between them is rewritten, so anything you write
/// above or below survives.
enum DefaultTemplate {

    static let text = """
        ---
        title: "{{book.titleYaml}}"
        {{#book.author}}author: "{{book.author}}"
        {{/book.author}}source: kobo
        highlights: {{book.highlightCount}}
        last_synced: {{syncDate}}
        ---

        # {{book.title}}
        {{#book.author}}*{{book.author}}*
        {{/book.author}}
        <!-- kobo-sync:start -->
        {{#highlights}}
        > {{text}}

        {{#note}}**Note:** {{note}}

        {{/note}}{{#meta}}*— {{meta}}*

        {{/meta}}
        {{/highlights}}
        <!-- kobo-sync:end -->
        """
}
