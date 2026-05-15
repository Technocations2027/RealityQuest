// Game/QuestBank.swift

import Foundation

class QuestBank {
    private var quests: [Quest] = []
    private var currentIndex: Int = 0

    init() {
        load()
        shuffle()
    }

    private func load() {
        guard let url = Bundle.main.url(forResource: "quests", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([Quest].self, from: data)
        else {
            print("QuestBank: failed to load quests.json")
            return
        }
        quests = decoded
    }

    private func shuffle() {
        quests.shuffle()
    }

    func next() -> Quest? {
        guard currentIndex < quests.count else { return nil }
        let quest = quests[currentIndex]
        currentIndex += 1
        return quest
    }

    func reset() {
        currentIndex = 0
        shuffle()
    }

    var remaining: Int {
        quests.count - currentIndex
    }
}
