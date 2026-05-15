// Glasses/CameraStreamHandler.swift

import Foundation
import MWDATCamera
import CoreVideo
import CoreMedia
import VideoToolbox

class CameraStreamHandler {
    private var decompressionSession: VTDecompressionSession?
    private var formatDescription: CMVideoFormatDescription?
    private var decodeCount: Int = 0

    var onFrameHandlers: [(CVPixelBuffer) -> Void] = []

    func receive(frame: VideoFrame) {
        let sampleBuffer = frame.sampleBuffer

        // Try raw first
        if let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) {
            for handler in onFrameHandlers { handler(pixelBuffer) }
            return
        }

        // HEVC compressed — decode with VideoToolbox
        guard let formatDesc = CMSampleBufferGetFormatDescription(sampleBuffer) else {
            print("CameraStreamHandler: no format description")
            return
        }

        if formatDesc != formatDescription {
            formatDescription = formatDesc
            setupDecompressionSession(formatDescription: formatDesc)
        }

        guard let session = decompressionSession else { return }

        var flagsOut = VTDecodeInfoFlags()
        VTDecompressionSessionDecodeFrame(
            session,
            sampleBuffer: sampleBuffer,
            flags: [._EnableAsynchronousDecompression],
            frameRefcon: nil,
            infoFlagsOut: &flagsOut
        )
    }

    private func setupDecompressionSession(formatDescription: CMVideoFormatDescription) {
        decompressionSession = nil

        let imageBufferAttributes: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA
        ]

        var callback = VTDecompressionOutputCallbackRecord(
            decompressionOutputCallback: { refcon, _, status, _, imageBuffer, _, _ in
                guard status == noErr, let pixelBuffer = imageBuffer else { return }
                let handler = Unmanaged<CameraStreamHandler>.fromOpaque(refcon!).takeUnretainedValue()
                handler.decodeCount += 1
                guard handler.decodeCount % 8 == 0 else { return }
                for h in handler.onFrameHandlers { h(pixelBuffer) }
            },
            decompressionOutputRefCon: Unmanaged.passUnretained(self).toOpaque()
        )

        VTDecompressionSessionCreate(
            allocator: nil,
            formatDescription: formatDescription,
            decoderSpecification: nil,
            imageBufferAttributes: imageBufferAttributes as CFDictionary,
            outputCallback: &callback,
            decompressionSessionOut: &decompressionSession
        )
    }

    func reset() {
        decodeCount = 0
        decompressionSession = nil
        formatDescription = nil
    }
}
