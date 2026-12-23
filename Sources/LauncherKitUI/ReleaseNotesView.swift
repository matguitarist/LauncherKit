import LauncherKit
import SwiftUI

/// Markdown release notes laid out as headings, paragraphs, and bullets, caching parsed blocks and inline
/// `AttributedString` values so SwiftUI redraws don't re-parse Markdown repeatedly.
public struct ReleaseNotesBody: View {
    let text: String
    let versionTag: String?

    public init(text: String, versionTag: String? = nil) {
        self.text = text
        self.versionTag = versionTag
    }

    public var body: some View {
        let blocks = Self.renderedBlocks(for: text, versionTag: versionTag)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(blocks) { block in
                switch block.kind {
                case .heading(let attributed):
                    Text(attributed)
                        .font(.subheadline.bold())
                        .fixedSize(horizontal: false, vertical: true)
                case .paragraph(let attributed):
                    Text(attributed)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                case .bullet(let attributed):
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: "•")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text(attributed)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                }
            }
        }
    }

    struct RenderedBlock: Identifiable {
        enum Kind {
            case heading(AttributedString)
            case paragraph(AttributedString)
            case bullet(AttributedString)
        }

        let id: Int
        let kind: Kind
    }

    private final class CachedBlocks: NSObject {
        let blocks: [RenderedBlock]
        init(_ blocks: [RenderedBlock]) { self.blocks = blocks }
    }

    private static let cache: NSCache<NSString, CachedBlocks> = {
        let cache = NSCache<NSString, CachedBlocks>()
        cache.countLimit = 64
        return cache
    }()

    static func renderedBlocks(for text: String, versionTag: String?) -> [RenderedBlock] {
        let key = "\(versionTag ?? "")\0\(text)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached.blocks
        }
        var rendered: [RenderedBlock] = []
        for (index, block) in ReleaseNotes.blocks(text).enumerated() {
            switch block {
            case .heading(let heading):
                if let versionTag, heading.contains(versionTag) { continue }
                rendered.append(RenderedBlock(id: index, kind: .heading(inlineMarkdown(heading))))
            case .paragraph(let paragraph):
                rendered.append(RenderedBlock(id: index, kind: .paragraph(inlineMarkdown(paragraph))))
            case .bullet(let bullet):
                rendered.append(RenderedBlock(id: index, kind: .bullet(inlineMarkdown(bullet))))
            }
        }
        cache.setObject(CachedBlocks(rendered), forKey: key)
        return rendered
    }

    private static func inlineMarkdown(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }
}
