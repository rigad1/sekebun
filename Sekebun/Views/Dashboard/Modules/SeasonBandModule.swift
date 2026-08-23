import SwiftUI

/// Where the crop sits in its year.
///
/// Context, not a reading: it carries no figure of its own, which is why it is a
/// band rather than an instrument and why it never competes with the verdict.
struct SeasonBandModule: View {
    let context: CropDashboardContext

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            SekebunSectionLabel("Season rhythm")
            SeasonBandView(cropType: context.crop.type, size: .medium)
        }
    }
}
