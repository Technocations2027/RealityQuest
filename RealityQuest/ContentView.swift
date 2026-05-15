// ContentView.swift

import SwiftUI

@MainActor
struct ContentView: View {
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var gameLoop: GameLoop

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            GlassesPreviewView(layer: sessionManager.previewLayer)
                .ignoresSafeArea()
                .opacity(0.6)

            VStack(spacing: 32) {

                // Status row
                HStack(spacing: 12) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(sessionManager.isRegistered ? Color.blue : Color.gray)
                            .frame(width: 8, height: 8)
                        Text(sessionManager.isRegistered ? "Registered" : "Unregistered")
                            .foregroundColor(.gray)
                            .font(.caption2)
                    }

                    HStack(spacing: 6) {
                        Circle()
                            .fill(sessionManager.isConnected ? Color.green : Color.red)
                            .frame(width: 8, height: 8)
                        Text(sessionManager.isConnected ? "Streaming" : "Not streaming")
                            .foregroundColor(.gray)
                            .font(.caption2)
                    }
                }
                .padding(.top, 16)

                Spacer()

                // Game state
                switch gameLoop.state {
                case .idle:
                    VStack(spacing: 20) {
                        Text("Reality Quest")
                            .font(.largeTitle.bold())
                            .foregroundColor(.white)

                        Text(sessionManager.isConnected
                             ? "Put your glasses on and start."
                             : "Not connected to glasses.")
                            .foregroundColor(.gray)
                            .multilineTextAlignment(.center)

                        if sessionManager.isConnected {
                            startButton
                        } else {
                            Button("Retry Connection") {
                                sessionManager.retryStream()
                            }
                            .font(.headline)
                            .foregroundColor(.black)
                            .padding(.horizontal, 36)
                            .padding(.vertical, 14)
                            .background(Color.orange)
                            .clipShape(Capsule())

                            ProgressView()
                                .tint(.white)
                        }
                    }

                case .questing(let quest):
                    VStack(spacing: 16) {
                        if gameLoop.timeRemaining > 0 {
                            Text("\(gameLoop.timeRemaining)s")
                                .font(.system(size: 56, weight: .bold, design: .monospaced))
                                .foregroundColor(gameLoop.timeRemaining < 10 ? .red : .white)
                                .shadow(color: .black, radius: 4)
                        }

                        Text(quest.speech)
                            .font(.title2.weight(.medium))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                            .shadow(color: .black, radius: 4)

                        Text("Score: \(gameLoop.score)")
                            .foregroundColor(.white)
                            .font(.callout)
                            .shadow(color: .black, radius: 4)

                        Button("Skip") {
                            gameLoop.skip()
                        }
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.7))
                        .padding(.top, 4)
                        .shadow(color: .black, radius: 4)
                    }

                case .confirming:
                    VStack(spacing: 16) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 72))
                            .foregroundColor(.green)
                            .shadow(color: .black, radius: 4)
                        Text("Found it!")
                            .font(.title.bold())
                            .foregroundColor(.white)
                            .shadow(color: .black, radius: 4)
                    }

                case .complete:
                    VStack(spacing: 20) {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 64))
                            .foregroundColor(.yellow)
                            .shadow(color: .black, radius: 4)
                        Text("Quest Complete!")
                            .font(.largeTitle.bold())
                            .foregroundColor(.white)
                            .shadow(color: .black, radius: 4)
                        Text("Final Score: \(gameLoop.score)")
                            .font(.title2)
                            .foregroundColor(.green)
                            .shadow(color: .black, radius: 4)
                        startButton
                    }
                }

                Spacer()
            }
        }
        .onAppear {
            sessionManager.setup()
            sessionManager.startRegistration()
        }
        .onDisappear {
            sessionManager.stop()
        }
    }

    private var startButton: some View {
        Button {
            gameLoop.start()
        } label: {
            Text("Start Game")
                .font(.headline)
                .foregroundColor(.black)
                .padding(.horizontal, 36)
                .padding(.vertical, 14)
                .background(Color.white)
                .clipShape(Capsule())
        }
    }
}
