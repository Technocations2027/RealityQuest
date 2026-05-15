// Glasses/SessionManager.swift

import Foundation
import Combine
import UIKit
import MWDATCore
import MWDATCamera

@MainActor
class SessionManager: ObservableObject {
    @Published var isConnected: Bool = false
    @Published var isRegistered: Bool = false
    @Published var sessionState: String = "idle"
    @Published var isRetrying: Bool = false
    let previewLayer = GlassesPreviewLayer()

    private var deviceSession: DeviceSession?
    private var streamSession: StreamSession?
    private var stateToken: (any AnyListenerToken)?
    private var frameToken: (any AnyListenerToken)?
    private var registrationTask: Task<Void, Never>?
    private var sessionTask: Task<Void, Never>?
    private var watchdogTask: Task<Void, Never>?
    private var lastFrameTime: Date?
    private var sessionStarted: Bool = false

    private let streamHandler: CameraStreamHandler

    init(streamHandler: CameraStreamHandler) {
        self.streamHandler = streamHandler
    }

    func setup() {
        print("SessionManager: configured")
    }

    func startRegistration() {
        registrationTask = Task { [weak self] in
            guard let self else { return }

            // Already registered from a previous session — skip straight to permission + stream.
            if Wearables.shared.registrationState == .registered {
                print("SessionManager: already registered, requesting permission...")
                self.isRegistered = true
                await self.requestPermissionAndStart()
                return
            }

            do {
                try await Wearables.shared.startRegistration()
                print("SessionManager: registration started, waiting for Meta AI callback...")
            } catch {
                print("SessionManager: startRegistration error — \(error)")
            }

            for await state in Wearables.shared.registrationStateStream() {
                print("SessionManager: registration state → \(state)")
                if state == .registered {
                    self.isRegistered = true
                    await self.requestPermissionAndStart()
                    break
                }
            }
        }
    }

    func handleUrl(_ url: URL) async {
        do {
            _ = try await Wearables.shared.handleUrl(url)
            print("SessionManager: handleUrl succeeded")
        } catch {
            print("SessionManager: handleUrl error — \(error)")
        }
        // registrationStateStream in startRegistration will fire .registered
        // and trigger the session — do nothing else here
    }

    private func requestPermissionAndStart() async {
        for attempt in 1...5 {
            do {
                let status = try await Wearables.shared.requestPermission(.camera)
                print("SessionManager: camera status = \(status) (attempt \(attempt))")
                if status == .granted {
                    await startSessionWithRetry()
                    return
                }
            } catch {
                print("SessionManager: permission attempt \(attempt) failed — \(error)")
            }
            print("SessionManager: glasses not ready, retrying...")
            try? await Task.sleep(for: .seconds(2))
        }
        print("SessionManager: permission failed after 5 attempts")
    }

    private func startSessionWithRetry() async {
        guard !sessionStarted else {
            print("SessionManager: session already started, skipping retry loop")
            return
        }
        sessionStarted = true
        var attempt = 0

        while !Task.isCancelled {
            attempt += 1
            isRetrying = attempt > 1
            print("SessionManager: session attempt \(attempt)...")
            await tearDownStream()
            try? await Task.sleep(for: .seconds(attempt == 1 ? 1 : 5))
            await startSession()
            try? await Task.sleep(for: .seconds(8))

            if isConnected {
                isRetrying = false
                startWatchdog()
                sessionStarted = false
                return
            }
            print("SessionManager: stream did not become active, retrying...")
        }
        sessionStarted = false
    }

    private func startSession() async {
        guard streamSession == nil else {
            print("SessionManager: session already running, skipping")
            return
        }

        do {
            let selector = AutoDeviceSelector(wearables: Wearables.shared)

            print("SessionManager: waiting for eligible device...")
            var eligible = false
            for _ in 0..<30 {
                do {
                    let testSession = try Wearables.shared.createSession(deviceSelector: selector)
                    testSession.stop()
                    eligible = true
                    break
                } catch {
                    try? await Task.sleep(for: .seconds(1))
                }
            }
            guard eligible else {
                print("SessionManager: no eligible device found")
                return
            }
            try? await Task.sleep(for: .seconds(1))

            let session = try Wearables.shared.createSession(deviceSelector: selector)
            self.deviceSession = session

            try session.start()
            print("SessionManager: waiting for .started state...")
            for await state in session.stateStream() {
                print("SessionManager: device session state → \(state)")
                if state == .started { break }
                if state == .stopped { return }
            }

            let config = StreamSessionConfig(videoCodec: .hvc1, resolution: .low, frameRate: 15)
            guard let stream = try? session.addStream(config: config) else {
                print("SessionManager: addStream failed")
                return
            }
            self.streamSession = stream

            stateToken = stream.statePublisher.listen { [weak self] state in
                Task { @MainActor in
                    self?.isConnected = (state == .streaming)
                    self?.sessionState = "\(state)"
                    print("SessionManager: stream state → \(state)")
                    if state == .stopped || state == .stopping {
                        self?.streamSession = nil
                        self?.deviceSession = nil
                        self?.isConnected = false
                    }
                }
            }

            let layer = previewLayer
            let handler = streamHandler
            var frameCount = 0
            frameToken = stream.videoFramePublisher.listen { [weak self] frame in
                frameCount += 1
                if frameCount <= 3 { print("SessionManager: frame \(frameCount) received") }
                let buf = frame.sampleBuffer
                Task { @MainActor in
                    self?.lastFrameTime = Date()
                    layer.enqueue(buf)
                }
                handler.receive(frame: frame)
            }

            await stream.start()
            print("SessionManager: stream started")

        } catch {
            print("SessionManager: session error — \(error)")
        }
    }

    private func startWatchdog() {
        watchdogTask?.cancel()
        watchdogTask = Task { [weak self] in
            guard let self else { return }
            try? await Task.sleep(for: .seconds(12))
            guard !Task.isCancelled else { return }
            if self.isConnected && self.lastFrameTime == nil {
                print("SessionManager: watchdog — zombie stream, restarting...")
                self.sessionStarted = false
                await self.startSessionWithRetry()
            }
        }
    }

    private func tearDownStream() async {
        watchdogTask?.cancel()
        watchdogTask = nil
        stateToken = nil
        frameToken = nil
        if let stream = streamSession {
            await stream.stop()
        }
        deviceSession?.stop()
        try? await Task.sleep(for: .seconds(2))
        streamSession = nil
        deviceSession = nil
        lastFrameTime = nil
        isConnected = false
    }

    func retryStream() {
        sessionStarted = false
        sessionTask?.cancel()
        sessionTask = Task {
            await startSessionWithRetry()
        }
    }

    func stop() {
        registrationTask?.cancel()
        sessionTask?.cancel()
        watchdogTask?.cancel()
        sessionStarted = false
        Task {
            await tearDownStream()
        }
    }
}
