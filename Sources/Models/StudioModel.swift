import SwiftUI
import UIKit
import Combine

/// Owns the current source image, live parameters, and the traced result. Tuning
/// a control kicks off a debounced re-trace off the main actor so the UI stays
/// fluid.
@MainActor
final class StudioModel: ObservableObject {
    @Published var sourceImage: UIImage?
    @Published var params: TraceParams = .default {
        didSet { scheduleTrace() }
    }
    @Published private(set) var result: TraceResult = .empty
    @Published private(set) var isTracing = false
    @Published var title: String = ""

    /// Bumped every time a trace completes — the preview redraws off this.
    @Published private(set) var traceGeneration = 0

    private var traceTask: Task<Void, Never>?
    private var debounce: Task<Void, Never>?

    init() {}

    /// Load the bundled sample and trace it immediately.
    func loadSample() {
        sourceImage = SampleImage.make()
        title = ""
        retrace()
    }

    func loadPhoto(_ image: UIImage) {
        sourceImage = image
        title = ""
        retrace()
    }

    func reset() {
        params = .default
    }

    /// Debounced re-trace triggered by parameter changes.
    private func scheduleTrace() {
        debounce?.cancel()
        debounce = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 180_000_000) // 180 ms
            if Task.isCancelled { return }
            await MainActor.run { self?.retrace() }
        }
    }

    /// Run a trace now.
    func retrace() {
        guard let image = sourceImage else { return }
        traceTask?.cancel()
        isTracing = true
        let params = self.params
        traceTask = Task.detached(priority: .userInitiated) { [weak self] in
            let outcome: TraceResult
            do {
                outcome = try ContourTracer.trace(image, params: params)
            } catch {
                outcome = .empty
            }
            if Task.isCancelled { return }
            await MainActor.run {
                guard let self else { return }
                self.result = outcome
                self.isTracing = false
                self.traceGeneration &+= 1
            }
        }
    }

    /// Restore a saved project into the studio.
    func restore(image: UIImage?, params: TraceParams, title: String) {
        self.title = title
        self.sourceImage = image
        // Assign params without triggering the debounce path twice.
        self.params = params
        retrace()
    }
}
