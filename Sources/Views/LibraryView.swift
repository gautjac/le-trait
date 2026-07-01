import SwiftUI
import SwiftData

struct LibraryView: View {
    @ObservedObject var studio: StudioModel
    let switchToStudio: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TraitProject.modifiedAt, order: .reverse) private var projects: [TraitProject]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()
                if projects.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(projects) { project in
                                ProjectRow(project: project)
                                    .onTapGesture { open(project) }
                                    .contextMenu {
                                        Button(role: .destructive) { delete(project) } label: {
                                            Label(L("lib.delete", "Supprimer"), systemImage: "trash")
                                        }
                                    }
                            }
                        }
                        .padding(16)
                    }
                }
            }
            .navigationTitle(L("tab.library", "Recueil"))
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "scribble.variable")
                .font(.system(size: 44))
                .foregroundStyle(Theme.inkFaint)
            Text(L("lib.empty.title", "Aucun tracé enregistré"))
                .font(Theme.serif(20, .semibold)).foregroundStyle(Theme.ink)
            Text(L("lib.empty.body", "Retracez une photo dans l'Atelier, puis enregistrez-la ici."))
                .font(Theme.mono(12)).foregroundStyle(Theme.inkFaint)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
    }

    private func open(_ project: TraitProject) {
        let image = project.photoData.flatMap { UIImage(data: $0) }
        studio.restore(image: image, params: project.params, title: project.title)
        switchToStudio()
    }

    private func delete(_ project: TraitProject) {
        modelContext.delete(project)
        try? modelContext.save()
    }
}

private struct ProjectRow: View {
    let project: TraitProject

    var body: some View {
        HStack(spacing: 14) {
            thumb
            VStack(alignment: .leading, spacing: 4) {
                Text(project.title)
                    .font(Theme.serif(18, .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(String(format: L("lib.contours", "%d traits"), project.contourCount))
                    .font(Theme.mono(11)).foregroundStyle(Theme.inkFaint)
                Text(project.modifiedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(Theme.mono(10)).foregroundStyle(Theme.inkFaint)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Theme.inkFaint)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.paperDeep)
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.hairline, lineWidth: 1))
        )
    }

    private var thumb: some View {
        Group {
            if let data = project.photoData, let ui = UIImage(data: data) {
                Image(uiImage: ui).resizable().scaledToFill()
            } else {
                Rectangle().fill(Theme.hairline)
                    .overlay(Image(systemName: "photo").foregroundStyle(Theme.inkFaint))
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.ink.opacity(0.5), lineWidth: 1))
    }
}
