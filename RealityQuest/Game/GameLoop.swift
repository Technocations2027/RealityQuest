// Game/GameLoop.swift

import Foundation
import Combine

enum QuestState {
    case idle
    case questing(Quest)
    case confirming(Quest)
    case complete
}

class GameLoop: ObservableObject {
    @Published var state: QuestState = .idle
    @Published var timeRemaining: Int = 0
    @Published var score: Int = 0

    private let bank: QuestBank
    private let matcher: QuestMatcher
    private let audio: AudioOutputManager
    private var timerCancellable: AnyCancellable?

    init(bank: QuestBank, matcher: QuestMatcher, audio: AudioOutputManager) {
        self.bank = bank
        self.matcher = matcher
        self.audio = audio
    }

    func start() {
        bank.reset()
        score = 0
        advanceToNextQuest()
    }
    

    func submit(detections: [Detection]) {
        guard case .questing(let quest) = state else { return }
        if matcher.match(detections: detections, quest: quest) {
            complete(quest: quest)
        }
    }
    
    func skip() {
        guard case .questing = state else { return }
        matcher.reset()
        stopTimer()
        audio.speak("Skipping.")
        advanceToNextQuest()
    }

    private func advanceToNextQuest() {
        matcher.reset()
        stopTimer()

        guard let quest = bank.next() else {
            state = .complete
            audio.speak("You completed all quests. Great run.")
            return
        }

        state = .questing(quest)
        audio.speak(quest.speech)

        if let limit = quest.timeLimit {
            startTimer(seconds: limit, onExpire: {
                self.audio.speak("Time's up. Next quest.")
                self.advanceToNextQuest()
            })
        }
    }

    private func complete(quest: Quest) {
        stopTimer()
        score += 1
        state = .confirming(quest)
        audio.speak(quest.confirmation) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self.advanceToNextQuest()
            }
        }
    }

    private func startTimer(seconds: Int, onExpire: @escaping () -> Void) {
        timeRemaining = seconds
        timerCancellable = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                self.timeRemaining -= 1
                if self.timeRemaining <= 0 {
                    self.stopTimer()
                    onExpire()
                }
            }
    }

    private func stopTimer() {
        timerCancellable?.cancel()
        timerCancellable = nil
        timeRemaining = 0
    }

    func reset() {
        stopTimer()
        state = .idle
        score = 0
    }
}
