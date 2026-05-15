// RealityQuestApp.swift

import SwiftUI
import MWDATCore

@main
struct RealityQuestApp: App {
    private let streamHandler = CameraStreamHandler()
    private let audio = AudioOutputManager()
    private let sessionManager: SessionManager
    private let gameLoop: GameLoop
    private let detector = ObjectDetector()

    init() {
        try? Wearables.configure()

        let sm = SessionManager(streamHandler: streamHandler)
        let gl = GameLoop(
            bank: QuestBank(),
            matcher: QuestMatcher(),
            audio: audio
        )
        sessionManager = sm
        gameLoop = gl

        let det = detector
        streamHandler.onFrameHandlers.append { pixelBuffer in
            det?.detect(pixelBuffer: pixelBuffer) { detections in
                Task { @MainActor in gl.submit(detections: detections) }
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView(sessionManager: sessionManager, gameLoop: gameLoop)
                .onOpenURL { url in
                    Task { await sessionManager.handleUrl(url) }
                }
        }
    }
}
