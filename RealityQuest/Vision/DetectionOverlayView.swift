//Vision/DetectionOverlayView

import SwiftUI
import Vision

struct DetectionOverlayView: View {
    let detections: [Detection]
    let currentTargets: [String]

    var body: some View {
        GeometryReader { geo in
            ForEach(Array(detections.enumerated()), id: \.offset) { _, detection in
                let box = detection.boundingBox
                let rect = CGRect(
                    x: box.minX * geo.size.width,
                    y: (1 - box.maxY) * geo.size.height,
                    width: box.width * geo.size.width,
                    height: box.height * geo.size.height
                )
                let isTarget = currentTargets.contains(detection.label.lowercased())
                Rectangle()
                    .stroke(isTarget ? Color.green : Color.white, lineWidth: 2)
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
                Text(detection.label)
                    .font(.caption2)
                    .foregroundColor(isTarget ? .green : .white)
                    .position(x: rect.minX + 4, y: rect.minY + 8)
            }
        }
    }
}
