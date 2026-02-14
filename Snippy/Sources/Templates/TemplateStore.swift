import AppKit
import Foundation

@MainActor
final class TemplateStore: ObservableObject {
    static let shared = TemplateStore()

    @Published private(set) var templates: [TemplateDocument] = []

    private let templatesDirectoryURL: URL

    init(directoryURL: URL? = nil) {
        let directory: URL
        if let directoryURL {
            directory = directoryURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let root = appSupport.appendingPathComponent("Snippy", isDirectory: true)
            directory = root.appendingPathComponent("Templates", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        templatesDirectoryURL = directory
        load()
    }

    func load() {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: templatesDirectoryURL,
            includingPropertiesForKeys: nil
        )) ?? []

        let loaded = urls
            .filter { $0.pathExtension == "snippytemplate" }
            .compactMap { url -> TemplateDocument? in
                guard let data = try? Data(contentsOf: url) else { return nil }
                return try? JSONDecoder().decode(TemplateDocument.self, from: data)
            }
            .sorted { $0.createdAt > $1.createdAt }

        templates = loaded
    }

    func save(_ template: TemplateDocument) {
        let url = templateFileURL(for: template.id)
        guard let data = try? JSONEncoder().encode(template) else { return }
        do {
            try data.write(to: url, options: .atomic)
            if let index = templates.firstIndex(where: { $0.id == template.id }) {
                templates[index] = template
            } else {
                templates.insert(template, at: 0)
            }
            templates.sort { $0.createdAt > $1.createdAt }
        } catch {
            print("Failed to save template: \(error)")
        }
    }

    @discardableResult
    func createTemplate(
        from records: [CaptureRecord],
        title: String,
        layout: TemplateLayout
    ) -> TemplateDocument {
        let template = TemplateComposer.fromCaptureRecords(records, title: title, layout: layout)
        save(template)
        return template
    }

    func updateTitle(templateID: UUID, title: String) {
        mutateTemplate(templateID: templateID) { template in
            template.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    func updateFooter(templateID: UUID, footer: String?) {
        mutateTemplate(templateID: templateID) { template in
            let trimmed = footer?.trimmingCharacters(in: .whitespacesAndNewlines)
            template.footer = (trimmed?.isEmpty == true) ? nil : trimmed
        }
    }

    func updateSectionHeading(templateID: UUID, sectionID: UUID, heading: String) {
        mutateTemplate(templateID: templateID) { template in
            guard let sectionIndex = template.sections.firstIndex(where: { $0.id == sectionID }) else { return }
            template.sections[sectionIndex].heading = heading.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    func updateBlock(templateID: UUID, sectionID: UUID, blockID: UUID, title: String, note: String?) {
        mutateTemplate(templateID: templateID) { template in
            guard let sectionIndex = template.sections.firstIndex(where: { $0.id == sectionID }) else { return }
            guard let blockIndex = template.sections[sectionIndex].blocks.firstIndex(where: { $0.id == blockID }) else { return }
            template.sections[sectionIndex].blocks[blockIndex].title = title.trimmingCharacters(in: .whitespacesAndNewlines)
            template.sections[sectionIndex].blocks[blockIndex].note = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    func moveBlock(templateID: UUID, sectionID: UUID, blockID: UUID, direction: Int) {
        mutateTemplate(templateID: templateID) { template in
            guard let sectionIndex = template.sections.firstIndex(where: { $0.id == sectionID }) else { return }
            var blocks = template.sections[sectionIndex].blocks
            guard let index = blocks.firstIndex(where: { $0.id == blockID }) else { return }
            let destination = max(0, min(blocks.count - 1, index + direction))
            guard destination != index else { return }
            let item = blocks.remove(at: index)
            blocks.insert(item, at: destination)
            template.sections[sectionIndex].blocks = renumber(blocks)
        }
    }

    func appendBlock(templateID: UUID, sectionID: UUID) {
        mutateTemplate(templateID: templateID) { template in
            guard let sectionIndex = template.sections.firstIndex(where: { $0.id == sectionID }) else { return }
            var blocks = template.sections[sectionIndex].blocks
            blocks.append(
                TemplateBlock(
                    id: UUID(),
                    stepNumber: blocks.count + 1,
                    title: "Step \(blocks.count + 1)",
                    note: nil,
                    captureRecordID: nil
                )
            )
            template.sections[sectionIndex].blocks = renumber(blocks)
        }
    }

    func removeBlock(templateID: UUID, sectionID: UUID, blockID: UUID) {
        mutateTemplate(templateID: templateID) { template in
            guard let sectionIndex = template.sections.firstIndex(where: { $0.id == sectionID }) else { return }
            var blocks = template.sections[sectionIndex].blocks
            blocks.removeAll { $0.id == blockID }
            template.sections[sectionIndex].blocks = renumber(blocks)
        }
    }

    func remove(templateID: UUID) {
        let url = templateFileURL(for: templateID)
        try? FileManager.default.removeItem(at: url)
        templates.removeAll { $0.id == templateID }
    }

    func openInFinder(templateID: UUID) {
        let url = templateFileURL(for: templateID)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func exportMarkdown(
        templateID: UUID,
        library: CaptureLibraryStore,
        destinationURL: URL? = nil
    ) -> URL? {
        guard let template = templates.first(where: { $0.id == templateID }) else { return nil }
        let markdown = markdown(for: template, library: library)

        let url = destinationURL ?? templatesDirectoryURL.appendingPathComponent("\(safeFilename(template.title)).md")
        do {
            try markdown.data(using: .utf8)?.write(to: url, options: .atomic)
            return url
        } catch {
            print("Failed to export template markdown: \(error)")
            return nil
        }
    }

    func templateFileURL(for id: UUID) -> URL {
        templatesDirectoryURL.appendingPathComponent("\(id.uuidString).snippytemplate")
    }

    func markdown(for template: TemplateDocument, library: CaptureLibraryStore) -> String {
        var lines: [String] = []
        lines.append("# \(template.title)")
        lines.append("")
        lines.append("_Generated \(template.createdAt.formatted(date: .abbreviated, time: .shortened))_")
        lines.append("")

        let recordsByID = Dictionary(uniqueKeysWithValues: library.records.map { ($0.id, $0) })

        for section in template.sections {
            lines.append("## \(section.heading)")
            lines.append("")

            for block in section.blocks.sorted(by: { $0.stepNumber < $1.stepNumber }) {
                lines.append("### \(block.stepNumber). \(block.title)")
                if let note = block.note, !note.isEmpty {
                    lines.append(note)
                }
                if let recordID = block.captureRecordID,
                   let filePath = recordsByID[recordID]?.filePath {
                    lines.append("Capture: \(filePath)")
                }
                lines.append("")
            }
        }

        if let footer = template.footer, !footer.isEmpty {
            lines.append("---")
            lines.append(footer)
        }

        return lines.joined(separator: "\n")
    }

    private func safeFilename(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(.init(charactersIn: "-_ "))
        let cleaned = raw
            .components(separatedBy: allowed.inverted)
            .joined(separator: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Snippy_Template" : cleaned.replacingOccurrences(of: " ", with: "_")
    }

    private func mutateTemplate(templateID: UUID, mutation: (inout TemplateDocument) -> Void) {
        guard let index = templates.firstIndex(where: { $0.id == templateID }) else { return }
        var updated = templates[index]
        mutation(&updated)
        save(updated)
    }

    private func renumber(_ blocks: [TemplateBlock]) -> [TemplateBlock] {
        blocks.enumerated().map { index, block in
            var updated = block
            updated.stepNumber = index + 1
            if updated.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                updated.title = "Step \(index + 1)"
            }
            return updated
        }
    }
}
