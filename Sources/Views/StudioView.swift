import SwiftUI
import SwiftData

struct StudioView: View {
    @ObservedObject var studio: StudioModel
    @Environment(\.modelContext) private var modelContext

    @State private var showExport = false
    @State private var showSave = false
    @State private var drawProgress: Double = 1.0

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()
                BlueprintGrid().opacity(0.5)

                ScrollView {
                    VStack(spacing: 16) {
                        canvas
                        statsBar
                        actionRow
                        controls
                    }
                    .padding(16)
                }
            }
            .navigationTitle(L("app.name", "Le Trait"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.paper, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) { studio.reset() }
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .tint(Theme.inkSoft)
                }
            }
            .sheet(isPresented: $showExport) {
                ExportView(result: studio.result, params: studio.params,
                           title: studio.title.isEmpty ? "trait" : studio.title)
            }
            .sheet(isPresented: $showSave) {
                SaveSheet(studio: studio) { title in
                    saveProject(title: title)
                }
            }
        }
    }

    // MARK: - Canvas

    private var canvas: some View {
        ZStack {
            TracePreview(result: studio.result,
                         paper: Color(hex: studio.params.paperHex),
                         ink: Color(hex: studio.params.inkHex),
                         strokeWeight: studio.params.strokeWeight,
                         progress: drawProgress)
                .aspectRatio(previewAspect, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Theme.ink.opacity(0.85), lineWidth: 1.5)
                )
                .shadow(color: Theme.ink.opacity(0.12), radius: 12, x: 0, y: 6)

            if studio.isTracing {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small).tint(Theme.plotter)
                        Text(L("studio.tracing", "Tracé en cours…"))
                            .font(Theme.mono(11, .medium))
                            .foregroundStyle(Theme.inkSoft)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Capsule().fill(Theme.paper.opacity(0.9)))
                    .padding(.bottom, 12)
                }
            }
        }
        .onChange(of: studio.traceGeneration) { _, _ in
            // Plotter draw-on each time a fresh trace lands.
            drawProgress = 0
            withAnimation(.easeInOut(duration: 0.9)) { drawProgress = 1.0 }
        }
    }

    private var previewAspect: CGFloat {
        guard studio.result.width > 0, studio.result.height > 0 else { return 0.78 }
        return CGFloat(studio.result.width) / CGFloat(studio.result.height)
    }

    private var statsBar: some View {
        HStack {
            Image(systemName: "pencil.and.outline")
                .foregroundStyle(Theme.plotter)
            Text(String(format: L("studio.stats", "%d traits · %@ de course"),
                        studio.result.contourCount, lengthLabel))
                .font(Theme.mono(12, .medium))
                .foregroundStyle(Theme.inkSoft)
            Spacer()
        }
        .padding(.horizontal, 4)
    }

    private var lengthLabel: String {
        // Rough physical hint: assume the artwork prints ~20 cm wide.
        guard studio.result.width > 0 else { return "—" }
        let cmPerPx = 20.0 / Double(studio.result.width)
        let cm = studio.result.totalLength * cmPerPx
        if cm >= 100 { return String(format: "%.1f m", cm / 100) }
        return String(format: "%.0f cm", cm)
    }

    // MARK: - Actions

    private var actionRow: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                PhotoImportButton { studio.loadPhoto($0) }
                TraitButton(title: L("studio.sample", "Exemple"), system: "sparkles", tint: Theme.inkSoft) {
                    studio.loadSample()
                }
            }
            HStack(spacing: 10) {
                TraitButton(title: L("studio.save", "Enregistrer"), system: "tray.and.arrow.down",
                            tint: Theme.blueprint) {
                    showSave = true
                }
                TraitButton(title: L("studio.export", "Exporter"), system: "square.and.arrow.up",
                            filled: true, tint: Theme.plotter) {
                    showExport = true
                }
                .disabled(studio.result.strokes.isEmpty)
                .opacity(studio.result.strokes.isEmpty ? 0.5 : 1)
            }
        }
    }

    // MARK: - Controls

    private var controls: some View {
        VStack(spacing: 14) {
            ControlSection(title: L("ctrl.section.trace", "Détection")) {
                TraitSlider(label: L("ctrl.detail", "Détail"), value: $studio.params.detail, range: 0...1)
                TraitSlider(label: L("ctrl.threshold", "Seuil"), value: $studio.params.threshold, range: 0.05...0.95)
                TraitSlider(label: L("ctrl.contrast", "Contraste"), value: $studio.params.contrast, range: 0.5...3.0)
                TraitSlider(label: L("ctrl.blur", "Flou"), value: $studio.params.blur, range: 0...8, format: "%.1f")
                TraitSlider(label: L("ctrl.edge", "Contours"), value: $studio.params.edgeEmphasis, range: 0...1)
                Toggle(isOn: $studio.params.invert) {
                    Text(L("ctrl.invert", "Inverser")).font(Theme.mono(12, .medium)).foregroundStyle(Theme.inkSoft)
                }
                .tint(Theme.plotter)
            }

            ControlSection(title: L("ctrl.section.clean", "Nettoyage")) {
                TraitSlider(label: L("ctrl.minlen", "Longueur min."), value: $studio.params.minContourLength,
                            range: 0...120, format: "%.0f px")
                TraitSlider(label: L("ctrl.simplify", "Simplification"), value: $studio.params.simplify,
                            range: 0...5, format: "%.1f")
                TraitSlider(label: L("ctrl.smooth", "Lissage"), value: smoothBinding, range: 0...4, step: 1, format: "%.0f")
            }

            ControlSection(title: L("ctrl.section.line", "Le trait")) {
                Toggle(isOn: $studio.params.continuousLine) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("ctrl.continuous", "Ligne continue"))
                            .font(Theme.mono(12, .semibold)).foregroundStyle(Theme.ink)
                        Text(L("ctrl.continuous.help", "Relie tous les contours en un seul trait — pour le traceur à plume."))
                            .font(Theme.mono(10)).foregroundStyle(Theme.inkFaint)
                    }
                }
                .tint(Theme.plotter)
                TraitSlider(label: L("ctrl.weight", "Épaisseur"), value: $studio.params.strokeWeight,
                            range: 0.4...5.0, format: "%.1f pt")
            }

            ControlSection(title: L("ctrl.section.color", "Papier & encre")) {
                SwatchRow(label: L("ctrl.paper", "Papier"), hex: $studio.params.paperHex,
                          choices: ["#F4EFE4", "#FFFFFF", "#F1E7D0", "#E7ECEF", "#101014"])
                SwatchRow(label: L("ctrl.ink", "Encre"), hex: $studio.params.inkHex,
                          choices: ["#141210", "#2E4B57", "#D6552B", "#3B5E3B", "#F4EFE4"])
            }
        }
    }

    private var smoothBinding: Binding<Double> {
        Binding(get: { Double(studio.params.smooth) },
                set: { studio.params.smooth = Int($0.rounded()) })
    }

    // MARK: - Save

    private func saveProject(title: String) {
        let photoData = studio.sourceImage?.jpegData(compressionQuality: 0.85)
        let project = TraitProject(title: title.isEmpty ? "trait" : title,
                                   photoData: photoData,
                                   params: studio.params,
                                   contourCount: studio.result.contourCount,
                                   strokeLength: studio.result.totalLength)
        modelContext.insert(project)
        try? modelContext.save()
        studio.title = title
    }
}

/// The title prompt shown before saving a trace.
struct SaveSheet: View {
    @ObservedObject var studio: StudioModel
    let onSave: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 18) {
                    Text(L("save.title", "Titre du tracé"))
                        .font(Theme.mono(13, .semibold)).foregroundStyle(Theme.inkSoft)
                    TextField(L("save.placeholder", "Nature morte au vase"), text: $title)
                        .font(Theme.serif(20))
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.paperDeep))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.hairline))
                    Spacer()
                }
                .padding(20)
            }
            .navigationTitle(L("studio.save", "Enregistrer"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("save.cancel", "Annuler")) { dismiss() }.tint(Theme.inkSoft)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("save.confirm", "Enregistrer")) { onSave(title); dismiss() }
                        .tint(Theme.plotter).fontWeight(.semibold)
                }
            }
            .onAppear { title = studio.title }
        }
    }
}
