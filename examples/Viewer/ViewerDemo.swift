import SwiftUI

// Standalone theme for this synthetic example.
extension Color {
    static let dalxAccent = Color.mint
}

@main
struct ViewerDemo: App {
    var body: some Scene {
        WindowGroup("DALX · Synthetic geometry") {
            RegionPreview()
                .preferredColorScheme(.dark)
        }
        .windowResizability(.contentSize)
    }
}

struct RegionPreview: View {
    @State private var showRegion = true
    @State private var showArea = true
    @State private var region = ROIRectangle(start: CGPoint(x: 80, y: 60),
                                            end: CGPoint(x: 260, y: 160))
    private let size = CGSize(width: 420, height: 240)

    private func bounded(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(size.width, max(0, point.x)),
                y: min(size.height, max(0, point.y)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Drag to draw a region").font(.headline)
            Text("Synthetic canvas · 1 point represents 1 pixel").foregroundStyle(.secondary)
            ZStack(alignment: .topLeading) {
                Color.black
                if showRegion {
                    Rectangle().strokeBorder(Color.dalxAccent, lineWidth: 2)
                        .frame(width: region.rect.width, height: region.rect.height)
                        .offset(x: region.rect.minX, y: region.rect.minY)
                }
            }
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .gesture(DragGesture().onChanged { event in
                region = ROIRectangle(start: bounded(event.startLocation), end: bounded(event.location))
                showRegion = true
            })
            LayerRow(title: "Show region", isVisible: showRegion) { showRegion.toggle() }
            Toggle("Show area", isOn: $showArea).toggleStyle(CheckboxToggleStyle())
            Text(showArea && showRegion ? "Area   \(region.area, specifier: "%.1f") px²" : "Area hidden")
                .monospacedDigit()
        }
        .frame(width: size.width)
        .padding(24)
    }
}
