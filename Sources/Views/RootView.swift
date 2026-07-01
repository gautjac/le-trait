import SwiftUI

struct RootView: View {
    @StateObject private var studio = StudioModel()
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            StudioView(studio: studio)
                .tabItem {
                    Label(L("tab.atelier", "Atelier"), systemImage: "scribble.variable")
                }
                .tag(0)

            LibraryView(studio: studio, switchToStudio: { tab = 0 })
                .tabItem {
                    Label(L("tab.library", "Recueil"), systemImage: "books.vertical")
                }
                .tag(1)
        }
        .onAppear {
            if studio.sourceImage == nil { studio.loadSample() }
        }
    }
}
