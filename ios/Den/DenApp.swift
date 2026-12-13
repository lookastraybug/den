import SwiftUI

@main
struct DenApp: App {
    @State private var store = CareStore()
    var body: some Scene {
        WindowGroup {
            RootView().environment(store).tint(DenTheme.accent)
                .alert("Couldn’t save your change", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
                    Button("OK") { store.errorMessage = nil }
                } message: { Text(store.errorMessage ?? "") }
        }
    }
}
