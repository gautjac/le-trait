import SwiftUI

struct ExportView: View {
    let result: TraceResult
    let params: TraceParams
    let title: String

    @Environment(\.dismiss) private var dismiss

    @State private var format: ExportFormat = .svg
    @State private var paper: PaperFormat = .a4
    @State private var margin: Double = 0.5
    @State private var drawPaper = true

    @State private var shareURL: URL?
    @State private var showShare = false
    @State private var busy = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 18) {
                        previewThumb
                        formatPicker
                        paperPicker
                        marginSlider
                        Toggle(isOn: $drawPaper) {
                            Text(L("export.paperrect", "Fond papier"))
                                .font(Theme.mono(12, .medium)).foregroundStyle(Theme.inkSoft)
                        }
                        .tint(Theme.plotter)
                        .padding(.horizontal, 4)

                        Text(L("export.svg.note", "SVG vectoriel aux dimensions réelles — traceur, brodeuse, pochoir de tatouage."))
                            .font(Theme.mono(11))
                            .foregroundStyle(Theme.inkFaint)
                            .fixedSize(horizontal: false, vertical: true)

                        TraitButton(title: L("export.go", "Générer et partager"),
                                    system: "square.and.arrow.up", filled: true, tint: Theme.plotter) {
                            generate()
                        }
                        .disabled(busy)
                    }
                    .padding(20)
                }
            }
            .navigationTitle(L("export.title", "Exporter"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("save.cancel", "Annuler")) { dismiss() }.tint(Theme.inkSoft)
                }
            }
            .sheet(isPresented: $showShare) {
                if let url = shareURL { ShareSheet(items: [url]) }
            }
        }
    }

    private var previewThumb: some View {
        TracePreview(result: result,
                     paper: drawPaper ? Color(hex: params.paperHex) : .white,
                     ink: Color(hex: params.inkHex),
                     strokeWeight: params.strokeWeight)
            .frame(height: 200)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.ink.opacity(0.7), lineWidth: 1.4))
    }

    private var formatPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("export.format", "Format")).font(Theme.mono(11, .bold)).tracking(1.2).foregroundStyle(Theme.inkFaint)
            Picker("", selection: $format) {
                ForEach(ExportFormat.allCases) { f in Text(f.label).tag(f) }
            }
            .pickerStyle(.segmented)
        }
    }

    private var paperPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("export.paper", "Feuille")).font(Theme.mono(11, .bold)).tracking(1.2).foregroundStyle(Theme.inkFaint)
            Picker("", selection: $paper) {
                ForEach(PaperFormat.allCases) { p in Text(p.label).tag(p) }
            }
            .pickerStyle(.segmented)
        }
    }

    private var marginSlider: some View {
        TraitSlider(label: L("export.margin", "Marge"), value: $margin, range: 0...1.5, format: "%.2f in")
    }

    private func generate() {
        busy = true
        let options = TraitExporter.Options(
            format: format, paper: paper, marginInches: margin,
            strokeWeight: params.strokeWeight, inkHex: params.inkHex,
            paperHex: params.paperHex, drawPaperRect: drawPaper)
        let res = result
        let name = title
        Task.detached(priority: .userInitiated) {
            guard let out = TraitExporter.export(res, title: name, options: options) else {
                await MainActor.run { busy = false }
                return
            }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(out.filename)
            try? out.data.write(to: url, options: .atomic)
            await MainActor.run {
                shareURL = url
                busy = false
                showShare = true
            }
        }
    }
}
