import SwiftUI

/// Renders the bundled Help.md (headings, paragraphs, bullet and numbered lists, code blocks).
struct HelpView: View {
    private static let fallback = "# SK Origami Help\n\nHelp.md was not found in the app bundle."

    private let blocks: [String] = {
        let text = Bundle.main.url(forResource: "Help", withExtension: "md")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? HelpView.fallback
        return text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .newlines) }.filter { !$0.isEmpty }
    }()

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                        helpBlock(block).id(index)
                    }
                }
                .textSelection(.enabled)
                .frame(maxWidth: 700, alignment: .leading)
                .padding(30)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toolbar {
                ToolbarItem {
                    Menu("Contents") {
                        ForEach(blocks.indices.filter { blocks[$0].hasPrefix("## ") }, id: \.self) { index in
                            Button(String(blocks[index].dropFirst(3))) { reader.scrollTo(index, anchor: .top) }
                        }
                    }
                }
            }
        }
        .frame(minWidth: 520, minHeight: 400)
    }

    private func inline(_ text: String) -> Text {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return Text((try? AttributedString(markdown: text, options: options)) ?? AttributedString(text))
    }

    @ViewBuilder private func helpBlock(_ block: String) -> some View {
        let lines = block.components(separatedBy: "\n")
        if block.hasPrefix("# ") {
            Text(String(block.dropFirst(2))).font(.largeTitle).fontWeight(.semibold)
        } else if block.hasPrefix("## ") {
            Text(String(block.dropFirst(3))).font(.title2).fontWeight(.semibold).padding(.top, 8)
        } else if block.hasPrefix("### ") {
            Text(String(block.dropFirst(4))).font(.headline).padding(.top, 5)
        } else if block.hasPrefix("```") {
            Text(lines.dropFirst().dropLast().joined(separator: "\n"))
                .font(.system(.callout, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
        } else if lines.contains(where: { $0.hasPrefix("- ") || $0.hasPrefix("   - ") || $0.range(of: #"^\d+\. "#, options: .regularExpression) != nil }) {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(listItems(lines).enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(item.marker).foregroundStyle(.secondary).frame(minWidth: 16, alignment: .trailing)
                        inline(item.text).lineSpacing(3)
                    }
                    .padding(.leading, item.indent ? 24 : 0)
                }
            }
        } else {
            inline(block).font(.body).lineSpacing(4)
        }
    }

    private struct ListItem { var marker: String; var text: String; var indent: Bool }

    /// Groups continuation lines with their item and turns "- " / "1. " into markers.
    private func listItems(_ lines: [String]) -> [ListItem] {
        var items: [ListItem] = []
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let indent = line.hasPrefix("   ") || line.hasPrefix("\t")
            if trimmed.hasPrefix("- ") {
                items.append(ListItem(marker: "•", text: String(trimmed.dropFirst(2)), indent: indent))
            } else if let r = trimmed.range(of: #"^\d+\. "#, options: .regularExpression) {
                items.append(ListItem(marker: String(trimmed[..<r.upperBound]).trimmingCharacters(in: .whitespaces),
                                      text: String(trimmed[r.upperBound...]), indent: indent))
            } else if !items.isEmpty {
                items[items.count - 1].text += " " + trimmed
            } else {
                items.append(ListItem(marker: "", text: trimmed, indent: false))
            }
        }
        return items
    }
}
