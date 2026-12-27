import SwiftUI

struct DemoSidebar: View {
    @ObservedObject var viewModel: ViewerViewModel
    @State private var showWhy = false
    var body: some View {
        let layers = viewModel.layerManager
        let key = viewModel.selectedImage?.url.lastPathComponent
        VStack(alignment: .leading, spacing: 14) {
            Label("SYNTHETIC DEMO", systemImage: "square.stack.3d.up")
                .font(.caption.bold()).foregroundStyle(.cyan).padding(.top, 14)
            Text(viewModel.selectedImage?.name ?? "No case selected").font(.title2.bold())
            Text(viewModel.demoError ?? DemoCases.catalog.first(where: { $0.0 == key })?.2 ?? "Restore the examples to continue.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button("Why synthetic contours?", systemImage: "info.circle") { showWhy = true }
                .buttonStyle(.link)
                .popover(isPresented: $showWhy) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Why synthetic contours?").font(.headline)
                        Text("PhysioNet restricts sharing access to VinDr-CXR radiographs. Removing patient names does not give us permission to redistribute the images.")
                        Text("We draw ellipses from equations. The same shapes let you isolate what happens when a measurement loses its scale or a landmark. The viewer reads precomputed results from the public Python demo. No model runs here.")
                        Text("These examples test software behavior. They cannot establish accuracy on real X-rays.").foregroundStyle(.secondary)
                    }.fixedSize(horizontal: false, vertical: true).padding(20).frame(width: 350)
                }
            Divider()
            Text("Contours").font(.headline)
            if layers.segmentationContours.isEmpty {
                Text("No contours available").foregroundStyle(.secondary)
            } else {
                HStack {
                    ForEach(["Lung Right", "Lung Left", "Heart"], id: \.self) { name in
                        ContourSwitch(layers: layers, name: name)
                    }
                }
            }
            Divider()
            HStack {
                Text("Measurements").font(.headline)
                Spacer()
                Text("\(layers.measurements.filter { $0.status == "ok" }.count) of \(layers.measurements.count) available")
                    .foregroundStyle(.secondary).font(.caption)
            }
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(layers.measurements, id: \.name) { row in
                        MeasurementRow(measurement: row)
                        Divider()
                    }
                }
            }
            DisclaimerView()
        }
        .padding(16).frame(width: 320).background(Color.dalxPanel)
    }
}

private struct ContourSwitch: View {
    @ObservedObject var layers: LayerManager
    let name: String

    var body: some View {
        let active = layers.isSegmentationLayerActive(name)
        Toggle(name.replacingOccurrences(of: "Lung ", with: ""), isOn: Binding(
            get: { active },
            set: { value in
                if value != layers.isSegmentationLayerActive(name) {
                    layers.toggleSegmentationLayer(name)
                }
            }
        )).toggleStyle(CheckboxToggleStyle())
    }
}
