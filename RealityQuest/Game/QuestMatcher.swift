// Game/QuestMatcher.swift

import Foundation

class QuestMatcher {
    private let filter: DetectionFilter

    init(filter: DetectionFilter = DetectionFilter()) {
        self.filter = filter
    }

    // Returns true if the current quest is satisfied by the latest detections
    func match(detections: [Detection], quest: Quest) -> Bool {
        let confirmed = filter.process(detections: detections, targets: quest.targets)
        return confirmed != nil
    }

    func reset() {
        filter.reset()
    }
}
