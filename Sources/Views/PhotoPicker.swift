import SwiftUI
import PhotosUI

/// A thin PhotosPicker wrapper that hands back a `UIImage`.
struct PhotoImportButton: View {
    let onPick: (UIImage) -> Void
    @State private var selection: PhotosPickerItem?

    var body: some View {
        PhotosPicker(selection: $selection, matching: .images, photoLibrary: .shared()) {
            Label(L("studio.import", "Photo"), systemImage: "photo.on.rectangle.angled")
                .font(Theme.mono(13, .semibold))
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Theme.ink, lineWidth: 1.4)
                )
                .foregroundStyle(Theme.ink)
        }
        .onChange(of: selection) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    await MainActor.run { onPick(image) }
                }
                await MainActor.run { selection = nil }
            }
        }
    }
}

/// UIKit share sheet bridged into SwiftUI, for handing off the exported file URL.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
