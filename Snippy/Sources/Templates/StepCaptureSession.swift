import CoreGraphics
import Foundation

struct StepEvent: Identifiable, Codable {
    var id: UUID
    var timestamp: Date
    var location: CGPoint?
    var title: String?
    var note: String?
    var captureRecordID: UUID?
}

@MainActor
final class StepCaptureSession: ObservableObject {
    @Published var id = UUID()
    @Published var title: String
    @Published var startedAt = Date()
    @Published private(set) var events: [StepEvent] = []

    init(title: String) {
        self.title = title
    }

    func addEvent(
        location: CGPoint? = nil,
        title: String? = nil,
        note: String? = nil,
        captureRecordID: UUID? = nil
    ) {
        events.append(
            StepEvent(
                id: UUID(),
                timestamp: Date(),
                location: location,
                title: title,
                note: note,
                captureRecordID: captureRecordID
            )
        )
    }

    func removeEvent(id: UUID) {
        events.removeAll { $0.id == id }
        renumber()
    }

    func renumber() {
        for index in events.indices {
            if events[index].title == nil || events[index].title?.hasPrefix("Step ") == true {
                events[index].title = "Step \(index + 1)"
            }
        }
    }
}
