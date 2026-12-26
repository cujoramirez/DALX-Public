//
//  ImageCanvasView.swift
//  DALX
//

import SwiftUI
import UniformTypeIdentifiers

struct ImageCanvasView: View {

    @ObservedObject var viewModel: ViewerViewModel

    // MARK: - Tool States
    @State private var activeMeasurement: MeasurementLine? = nil
    @State private var activeROI: ROIRectangle? = nil

    @State private var hoveredLineId: UUID? = nil
    @State private var hoveredROIId: UUID? = nil

    @State private var isHoveringCanvas: Bool = false
    @State private var lastMagnification: CGFloat = 1.0

    var body: some View {
        GeometryReader { outerGeometry in
            ZStack {
                // MARK: - Global Outer Background Deselect
                Color.clear
                    .contentShape(Rectangle())
                    .allowsHitTesting(
                        viewModel.selectedTool == .pointer &&
                        viewModel.layerManager.selectedFindingID != nil
                    )
                    .onTapGesture {
                        viewModel.layerManager.selectFinding(nil)
                    }

                if let medicalImage = viewModel.selectedImage, let image = medicalImage.image {

                    Image(nsImage: image)
                        .resizable()
                        // A chest radiograph is typically 2-3k px on a side and
                        // is almost always being scaled to fit the canvas.
                        // Without an explicit filter SwiftUI resamples it
                        // cheaply, which is what made the displayed study look
                        // soft and slightly aliased next to the source DICOM.
                        // The pixels themselves were always full-resolution --
                        // this is purely how they were being resampled.
                        .interpolation(.high)
                        .antialiased(true)
                        .scaledToFit()
                        .brightness(viewModel.brightness)
                        .contrast(viewModel.contrast)
                        .overlay(
                            GeometryReader { innerGeometry in
                                ZStack {
                                    if viewModel.layerManager.showSegmentation {
                                        SegmentationOverlayView(
                                            viewModel: viewModel,
                                            imageSize: image.size,
                                            displaySize: innerGeometry.size
                                        )
                                    }

                                    if viewModel.showAnnotations && viewModel.layerManager.showBoundingBoxes {
                                        AnnotationOverlayView(viewModel: viewModel)
                                    }

                                    // The drag surface is behind labels so their delete buttons stay clickable.
                                    Color.clear
                                        .contentShape(Rectangle())
                                        .allowsHitTesting(viewModel.selectedTool == .measurement || viewModel.selectedTool == .roi)
                                        .gesture(
                                            DragGesture(minimumDistance: 0, coordinateSpace: .named("CanvasSpace"))
                                                .onChanged { value in
                                                    handleToolDragChanged(value: value, outerSize: outerGeometry.size, innerSize: innerGeometry.size)
                                                }
                                                .onEnded { _ in
                                                    handleToolDragEnded(imageId: medicalImage.id)
                                                }
                                        )
                                    let currentMeasurements = viewModel.measurementCache[medicalImage.id] ?? []
                                    ForEach(currentMeasurements) { line in
                                        measurementView(for: line, imageId: medicalImage.id, scale: innerGeometry.size.width / image.size.width)
                                    }
                                    if let active = activeMeasurement {
                                        measurementView(for: active, imageId: medicalImage.id, scale: innerGeometry.size.width / image.size.width)
                                    }

                                    let currentROIs = viewModel.roiCache[medicalImage.id] ?? []
                                    ForEach(currentROIs) { roi in
                                        roiView(for: roi, imageId: medicalImage.id, scale: innerGeometry.size.width / image.size.width)
                                    }
                                    if let activeROI = activeROI {
                                        roiView(for: activeROI, imageId: medicalImage.id, scale: innerGeometry.size.width / image.size.width)
                                    }


                                }
                            }
                        )
                        .rotationEffect(viewModel.rotation)
                        .scaleEffect(viewModel.zoom)
                        .offset(x: viewModel.offset.width, y: viewModel.offset.height)

                } else {
                    EmptyViewerView {
                        viewModel.loadExamples()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .background(
                TrackpadScrollHandler(isHovering: isHoveringCanvas) { delta in
                    viewModel.offset.width += delta.width
                    viewModel.offset.height += delta.height
                    viewModel.lastOffset = viewModel.offset
                }
            )
            // MARK: Cleaned up Canvas Pan/Zoom Gesture
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("CanvasSpace"))
                    .onChanged { value in
                        handleCanvasDragChanged(value: value)
                    }
                    .onEnded { value in
                        handleCanvasDragEnded(value: value)
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        guard value > 0.01, lastMagnification > 0.01 else { return }
                        let delta = value / lastMagnification
                        let newZoom = viewModel.zoom * delta
                        viewModel.zoom = min(max(0.1, newZoom), 5.0)
                        lastMagnification = value
                    }
                    .onEnded { _ in
                        lastMagnification = 1.0
                    }
            )
            .onHover { isHovering in
                isHoveringCanvas = isHovering
                updateCursor()
            }
            .onChange(of: viewModel.selectedTool) { _, newTool in
                updateCursor()
                if newTool != .measurement { activeMeasurement = nil }
                if newTool != .roi { activeROI = nil }
            }
            .onChange(of: viewModel.selectedImage?.id) { _, _ in
                activeMeasurement = nil
                activeROI = nil
                viewModel.offset = .zero
                viewModel.lastOffset = .zero
                viewModel.brightness = 0.0
                viewModel.lastBrightness = 0.0
                viewModel.contrast = 1.0
                viewModel.lastContrast = 1.0
            }
        }
        .coordinateSpace(name: "CanvasSpace")
    }

    // MARK: - Extracted Gesture Logic (Fixes Compiler Timeout)

    private func handleToolDragChanged(value: DragGesture.Value, outerSize: CGSize, innerSize: CGSize) {
        let trueStart = convertToImageSpace(rawPoint: value.startLocation, canvasSize: outerSize, imageSize: innerSize)
        let trueCurrent = convertToImageSpace(rawPoint: value.location, canvasSize: outerSize, imageSize: innerSize)

        if viewModel.selectedTool == .measurement {
            if activeMeasurement == nil {
                activeMeasurement = MeasurementLine(start: trueStart, end: trueCurrent)
            } else {
                activeMeasurement?.end = trueCurrent
            }
        } else if viewModel.selectedTool == .roi {
            if activeROI == nil {
                activeROI = ROIRectangle(start: trueStart, end: trueCurrent)
            } else {
                activeROI?.end = trueCurrent
            }
        }
    }

    private func handleToolDragEnded(imageId: UUID) {
        if viewModel.selectedTool == .measurement {
            if let finalMeasurement = activeMeasurement, finalMeasurement.distance > 5 {
                if viewModel.measurementCache[imageId] == nil {
                    viewModel.measurementCache[imageId] = []
                }
                viewModel.measurementCache[imageId]?.append(finalMeasurement)
            }
            activeMeasurement = nil

        } else if viewModel.selectedTool == .roi {
            if let finalROI = activeROI, finalROI.rect.width > 5 && finalROI.rect.height > 5 {
                if viewModel.roiCache[imageId] == nil {
                    viewModel.roiCache[imageId] = []
                }
                viewModel.roiCache[imageId]?.append(finalROI)
            }
            activeROI = nil
        }
    }

    private func handleCanvasDragChanged(value: DragGesture.Value) {
        switch viewModel.selectedTool {
        case .pan:
            viewModel.offset = CGSize(
                width: viewModel.lastOffset.width + value.translation.width,
                height: viewModel.lastOffset.height + value.translation.height
            )
        case .windowLevel:
            let deltaX = value.translation.width / 200.0
            let deltaY = value.translation.height / 200.0
            viewModel.contrast = max(0.1, viewModel.lastContrast + deltaX)
            viewModel.brightness = max(-1.0, min(1.0, viewModel.lastBrightness - deltaY))
        default: break
        }
    }

    private func handleCanvasDragEnded(value: DragGesture.Value) {
        switch viewModel.selectedTool {
        case .pan:
            viewModel.lastOffset = viewModel.offset
        case .windowLevel:
            viewModel.lastBrightness = viewModel.brightness
            viewModel.lastContrast = viewModel.contrast
        case .zoomIn:
            if abs(value.translation.width) < 5 && abs(value.translation.height) < 5 {
                withAnimation(.easeInOut(duration: 0.2)) {
                    viewModel.zoom *= 1.2
                }
            }
        case .zoomOut:
            if abs(value.translation.width) < 5 && abs(value.translation.height) < 5 {
                withAnimation(.easeInOut(duration: 0.2)) {
                    viewModel.zoom = max(0.1, viewModel.zoom / 1.2)
                }
            }
        default: break
        }
    }

    // MARK: - Private Methods

    private func convertToImageSpace(rawPoint: CGPoint, canvasSize: CGSize, imageSize: CGSize) -> CGPoint {
        let canvasMidX = canvasSize.width / 2
        let canvasMidY = canvasSize.height / 2
        let imageCenterX = canvasMidX + viewModel.offset.width
        let imageCenterY = canvasMidY + viewModel.offset.height
        let unscaledDeltaX = (rawPoint.x - imageCenterX) / viewModel.zoom
        let unscaledDeltaY = (rawPoint.y - imageCenterY) / viewModel.zoom
        let source = viewModel.selectedImage?.image?.size ?? imageSize
        let x = (unscaledDeltaX / max(1, imageSize.width) + 0.5) * source.width
        let y = (unscaledDeltaY / max(1, imageSize.height) + 0.5) * source.height
        return CGPoint(x: min(source.width, max(0, x)), y: min(source.height, max(0, y)))
    }

    @ViewBuilder
    private func measurementView(for source: MeasurementLine, imageId: UUID, scale: CGFloat) -> some View {
        let transform = CGAffineTransform(scaleX: scale, y: scale)
        let line = MeasurementLine(start: source.start.applying(transform), end: source.end.applying(transform))
        ZStack {
            Path { path in
                path.move(to: line.start)
                path.addLine(to: line.end)
            }
            .stroke(Color.yellow, style: StrokeStyle(lineWidth: 1.5, dash: [4]))

            Circle().fill(Color.yellow).frame(width: 6, height: 6).position(line.start)
            Circle().fill(Color.yellow).frame(width: 6, height: 6).position(line.end)

            HStack(spacing: 4) {
                Text(String(format: "%.1f px", source.distance))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.black)

                if hoveredLineId == source.id {
                    Button(action: {
                        viewModel.measurementCache[imageId]?.removeAll { $0.id == source.id }
                    }) {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.red)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(Color.yellow)
            .cornerRadius(4)
            .onHover { hovering in
                if hovering { hoveredLineId = source.id }
                else if hoveredLineId == source.id { hoveredLineId = nil }
            }
            .scaleEffect(1 / viewModel.zoom)
            .offset(y: -16 / viewModel.zoom)
            .position(x: (line.start.x + line.end.x) / 2, y: (line.start.y + line.end.y) / 2)
        }
    }

    @ViewBuilder
    private func roiView(for source: ROIRectangle, imageId: UUID, scale: CGFloat) -> some View {
        let transform = CGAffineTransform(scaleX: scale, y: scale)
        let roi = ROIRectangle(start: source.start.applying(transform), end: source.end.applying(transform))
        ZStack {
            Rectangle()
                .stroke(Color.green, style: StrokeStyle(lineWidth: 1.5, dash: [4]))
                .frame(width: roi.rect.width, height: roi.rect.height)
                .position(x: roi.rect.midX, y: roi.rect.midY)

            HStack(spacing: 4) {
                Text(String(format: "Area: %.0f px²", source.area))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.black)

                if hoveredROIId == source.id {
                    Button(action: {
                        viewModel.roiCache[imageId]?.removeAll { $0.id == source.id }
                    }) {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.red)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(Color.green)
            .cornerRadius(4)
            .onHover { hovering in
                if hovering { hoveredROIId = source.id }
                else if hoveredROIId == source.id { hoveredROIId = nil }
            }
            .scaleEffect(1 / viewModel.zoom)
            .offset(y: -16 / viewModel.zoom)
            .position(x: roi.rect.midX, y: roi.rect.minY)
        }
    }

    private func updateCursor() {
        NSCursor.pop()
        if isHoveringCanvas {
            switch viewModel.selectedTool {
            case .pan: NSCursor.openHand.push()
            case .measurement, .roi: NSCursor.crosshair.push()
            case .windowLevel: NSCursor.resizeUpDown.push()
            case .zoomIn, .zoomOut: NSCursor.crosshair.push()
            default: NSCursor.arrow.push()
            }
        }
    }

}
