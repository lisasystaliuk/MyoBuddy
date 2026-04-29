import Foundation
import SwiftData

@Model
final class UserProfile {
    var id: UUID = UUID()

    init(id: UUID = UUID()) {
        self.id = id
    }
}
