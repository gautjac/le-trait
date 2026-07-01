import Foundation
import SwiftData

/// A saved trace: the source photo (stored as JPEG data on-device) plus the
/// exact `TraceParams` recipe, so re-opening reproduces the drawing precisely.
@available(iOS 17.0, *)
@Model
final class TraitProject {
    var id: UUID
    var title: String
    var createdAt: Date
    var modifiedAt: Date

    /// The source photo, JPEG-encoded. Kept external so the store stays light.
    @Attribute(.externalStorage) var photoData: Data?

    /// The trace recipe, JSON-encoded (`TraceParams`).
    var paramsData: Data

    /// Cached stats for the library row.
    var contourCount: Int
    var strokeLength: Double

    init(id: UUID = UUID(),
         title: String,
         photoData: Data?,
         params: TraceParams,
         contourCount: Int = 0,
         strokeLength: Double = 0) {
        self.id = id
        self.title = title
        self.createdAt = Date()
        self.modifiedAt = Date()
        self.photoData = photoData
        self.paramsData = (try? JSONEncoder().encode(params)) ?? Data()
        self.contourCount = contourCount
        self.strokeLength = strokeLength
    }

    var params: TraceParams {
        get { (try? JSONDecoder().decode(TraceParams.self, from: paramsData)) ?? .default }
        set {
            paramsData = (try? JSONEncoder().encode(newValue)) ?? Data()
            modifiedAt = Date()
        }
    }
}
