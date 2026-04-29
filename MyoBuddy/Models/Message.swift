import Foundation
import SwiftData

@Model
final class Message {
    var id: UUID = UUID()

    init(id: UUID = UUID()) {
        self.id = id
    }
}
