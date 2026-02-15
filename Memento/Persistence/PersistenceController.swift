import Foundation
import SwiftData

struct PersistenceController {
    static let shared = PersistenceController()
    let container: ModelContainer

    init(inMemory: Bool = false) {
        let schema = Schema([Book.self, Page.self, Element.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        do {
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }
}
