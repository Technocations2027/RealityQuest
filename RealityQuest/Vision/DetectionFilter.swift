// Vision/DetectionFilter.swift

import Foundation

class DetectionFilter {
    private let requiredConsecutiveHits: Int
    private let confidenceThreshold: Float
    private var hitCounts: [String: Int] = [:]

    init(requiredConsecutiveHits: Int = 2, confidenceThreshold: Float = 0.30) {
        self.requiredConsecutiveHits = requiredConsecutiveHits
        self.confidenceThreshold = confidenceThreshold
    }

    func process(detections: [Detection], targets: [String]) -> String? {
        let validLabels = detections
            .filter { $0.confidence >= confidenceThreshold }
            .map { $0.label }
            .filter { targets.contains($0) }

        for label in validLabels {
            hitCounts[label, default: 0] += 1
        }

        for key in hitCounts.keys where !validLabels.contains(key) {
            hitCounts[key] = 0
        }

        return hitCounts.first(where: { $0.value >= requiredConsecutiveHits })?.key
    }

    func reset() {
        hitCounts = [:]
    }
}
