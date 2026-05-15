import AVFoundation
import CoreMedia
import SwiftUI

final class GlassesPreviewLayer: UIView {
    private let displayLayer = AVSampleBufferDisplayLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        displayLayer.videoGravity = .resizeAspect
        displayLayer.backgroundColor = UIColor.black.cgColor
        layer.addSublayer(displayLayer)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        displayLayer.frame = bounds
    }

    func enqueue(_ buffer: CMSampleBuffer) {
        if displayLayer.status == .failed {
            displayLayer.flush()
        }
        var timing = CMSampleTimingInfo(
            duration: .invalid,
            presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()),
            decodeTimeStamp: .invalid
        )
        var restamped: CMSampleBuffer?
        CMSampleBufferCreateCopyWithNewTiming(
            allocator: nil,
            sampleBuffer: buffer,
            sampleTimingEntryCount: 1,
            sampleTimingArray: &timing,
            sampleBufferOut: &restamped
        )
        if let restamped {
            displayLayer.enqueue(restamped)
        }
    }
}

struct GlassesPreviewView: UIViewRepresentable {
    let layer: GlassesPreviewLayer
    func makeUIView(context: Context) -> GlassesPreviewLayer { layer }
    func updateUIView(_ uiView: GlassesPreviewLayer, context: Context) {}
}
