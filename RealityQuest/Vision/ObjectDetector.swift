// Vision/ObjectDetector.swift

import Vision
import CoreML
import UIKit

struct Detection {
    let label: String
    let confidence: Float
    let boundingBox: CGRect
}

class ObjectDetector {
    private var request: VNCoreMLRequest?
    private let model: VNCoreMLModel
    
    init?() {
        guard let coreMLModel = try? yolov8n(configuration: MLModelConfiguration()),
              let vnModel = try? VNCoreMLModel(for: coreMLModel.model)
        else {
            print("ObjectDetector: failed to load yolov8n model")
            return nil
        }
        self.model = vnModel
        self.request = VNCoreMLRequest(model: vnModel)
        self.request?.imageCropAndScaleOption = .scaleFill
    }
    
    func detect(pixelBuffer: CVPixelBuffer, completion: @escaping ([Detection]) -> Void) {
        guard let request = request else {
            completion([])
            return
        }
        
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
        
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try handler.perform([request])
                let results = self.parseResults(request.results)
                completion(results)
            } catch {
                print("ObjectDetector: inference error — \(error)")
                completion([])
            }
        }
    }
    
    private func parseResults(_ results: [VNObservation]?) -> [Detection] {
        guard let observations = results as? [VNRecognizedObjectObservation] else {
            return []
        }
        
        return observations
            .filter { $0.confidence > 0.45 }
            .compactMap { obs in
                guard let label = obs.labels.first?.identifier else { return nil }
                return Detection(label: label, confidence: obs.confidence, boundingBox: obs.boundingBox)
            }
    }
}
