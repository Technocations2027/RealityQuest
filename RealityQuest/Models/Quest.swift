// Models/Quest.swift

import Foundation

struct Quest: Codable, Identifiable {
    let id: String
    let speech: String
    let confirmation: String
    let targets: [String]
    let timeLimit: Int?
}
