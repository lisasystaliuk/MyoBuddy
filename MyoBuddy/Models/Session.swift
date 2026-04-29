import Foundation
import SwiftData

@Model
final class Session {
    var id: UUID = UUID()

    init(id: UUID = UUID()) {
        self.id = id
    }
}
