//
//  ViewerView.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

import SwiftUI

enum CanvasFocus {
    case primary
    case secondary
}

struct ViewerView: View {

    @StateObject private var viewModel: ViewerViewModel

    init(model: ViewerViewModel? = nil) {
        _viewModel = StateObject(wrappedValue: model ?? ViewerViewModel())
    }
    @StateObject private var secondaryViewModel = ViewerViewModel()

    // MARK: 1. Track the Active Canvas
    @State private var focusedCanvas: CanvasFocus = .primary

    @State private var isLeftSidebarVisible: Bool = true
    @State private var isExportPresented = false
    @AppStorage("showEdgeRulers") private var showEdgeRulers: Bool = false

    var body: some View {

        HStack(spacing: 0) {

            // MARK: - Left Sidebar
            if isLeftSidebarVisible {
                // We can now safely make this dynamic again because the secondary brain will have the images!
                ImageSidebarView(
                    viewModel: focusedCanvas == .primary ? viewModel : secondaryViewModel
                )
                .transition(.move(edge: .leading))

                Divider()
                    .background(Color.black.opacity(0.6))
            }

            // MARK: - Main Viewer
            ZStack {
                Color.dalxBackground

                Group {
                    switch viewModel.layoutMode {
                    case .single:
                        ImageCanvasView(viewModel: viewModel)
                        // Even in single view, we force the focus to remain primary
                            .onAppear { focusedCanvas = .primary }

                    case .splitHorizontal:
                        HSplitView {
                            // MARK: 3. Focus Rings & Tap Gestures
                            ImageCanvasView(viewModel: viewModel)
                                .overlay(
                                    Rectangle()
                                        .stroke(focusedCanvas == .primary ? Color.blue : Color.clear, lineWidth: 3)
                                )
                            // simultaneousGesture ensures we don't break your drawing tools!
                                .simultaneousGesture(TapGesture().onEnded { focusedCanvas = .primary })

                            ImageCanvasView(viewModel: secondaryViewModel)
                                .overlay(
                                    Rectangle()
                                        .stroke(focusedCanvas == .secondary ? Color.blue : Color.clear, lineWidth: 3)
                                )
                                .simultaneousGesture(TapGesture().onEnded { focusedCanvas = viewModel.layoutMode == .single ? .primary : .secondary })
                        }

                    case .splitVertical:
                        VSplitView {
                            ImageCanvasView(viewModel: viewModel)
                                .overlay(
                                    Rectangle()
                                        .stroke(focusedCanvas == .primary ? Color.blue : Color.clear, lineWidth: 3)
                                )
                                .simultaneousGesture(TapGesture().onEnded { focusedCanvas = .primary })

                            ImageCanvasView(viewModel: secondaryViewModel)
                                .overlay(
                                    Rectangle()
                                        .stroke(focusedCanvas == .secondary ? Color.blue : Color.clear, lineWidth: 3)
                                )
                                .simultaneousGesture(TapGesture().onEnded { focusedCanvas = viewModel.layoutMode == .single ? .primary : .secondary })
                        }
                    }
                }

                if showEdgeRulers {
                    edgeRulersOverlay()
                        .allowsHitTesting(false)
                }

                VStack(spacing: 0) {
                    HStack(alignment: .top, spacing: 8) {
                        ToolboxView(
                            selectedTool: $viewModel.selectedTool,
                            layoutMode: viewModel.layoutMode,
                            onExport: {
                                if (focusedCanvas == .primary ? viewModel : secondaryViewModel).selectedImage != nil { isExportPresented = true }
                            }
                        )

                        Spacer()
                            .allowsHitTesting(false)

                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                showEdgeRulers.toggle()
                            }
                        } label: {
                            Image(systemName: "ruler")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(showEdgeRulers ? Color.dalxAccent : .white)
                                .frame(width: 44, height: 44)
                                .background(
                                    Circle()
                                        .fill(showEdgeRulers ? Color.dalxAccent.opacity(0.25) : Color.white.opacity(0.12))
                                )
                                .overlay(
                                    Circle()
                                        .stroke(
                                            showEdgeRulers ? Color.dalxAccent : Color.white.opacity(0.12),
                                            lineWidth: 1
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .help("Toggle Edge Rulers (⌘R)")

                        ZoomMenu(
                            viewModel: focusedCanvas == .primary ? viewModel : secondaryViewModel
                        )

                    }
                    .padding(.horizontal, 24)
                    .padding(.top, showEdgeRulers ? 56 : 24)

                    Spacer()
                        .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // MARK: Keep the comparison pane in sync

            .onAppear {
                if viewModel.images.isEmpty { viewModel.loadExamples() }
            }
            .onChange(of: viewModel.images.map { $0.id }) { _, _ in
                let images = viewModel.images
                secondaryViewModel.images = images
                if let selected = secondaryViewModel.selectedImageID,
                   !images.contains(where: { $0.id == selected }) {
                    secondaryViewModel.selectedImageID = nil
                    secondaryViewModel.layerManager.clearAIResults()
                }
            }
            .onChange(of: viewModel.aiDataCache.keys.sorted { $0.uuidString < $1.uuidString }) { _, _ in
                let cache = viewModel.aiDataCache
                secondaryViewModel.aiDataCache = cache
                if secondaryViewModel.selectedImageID == nil, let first = secondaryViewModel.images.first {
                    secondaryViewModel.selectImage(first)
                }
            }
            .onChange(of: viewModel.selectedTool) { _, newTool in
                secondaryViewModel.selectedTool = newTool

                // MARK: Wrap in async to prevent SwiftUI State Collisions!
                DispatchQueue.main.async {
                    if newTool == .fitReset {
                        if let imageId = viewModel.selectedImage?.id {
                            withAnimation(.easeInOut(duration: 0.3)) { viewModel.resetState(for: imageId) }
                        }
                        if let secImageId = secondaryViewModel.selectedImage?.id {
                            withAnimation(.easeInOut(duration: 0.3)) { secondaryViewModel.resetState(for: secImageId) }
                        }
                        viewModel.selectedTool = .pointer

                    } else if newTool == .splitHorizontal {
                        viewModel.layoutMode = viewModel.layoutMode == .splitHorizontal ? .single : .splitHorizontal

                        if viewModel.layoutMode != .single {
                            secondaryViewModel.images = viewModel.images
                            secondaryViewModel.aiDataCache = viewModel.aiDataCache
                            if let currentImg = viewModel.selectedImage {
                                secondaryViewModel.selectImage(viewModel.images.first(where: { $0.id != currentImg.id }) ?? currentImg)
                            }
                            focusedCanvas = viewModel.layoutMode == .single ? .primary : .secondary
                        }
                        // Safely revert the tool so you can still Pan and Measure while split!
                        viewModel.selectedTool = .pointer

                    } else if newTool == .splitVertical {
                        viewModel.layoutMode = viewModel.layoutMode == .splitVertical ? .single : .splitVertical

                        if viewModel.layoutMode != .single {
                            secondaryViewModel.images = viewModel.images
                            secondaryViewModel.aiDataCache = viewModel.aiDataCache
                            if let currentImg = viewModel.selectedImage {
                                secondaryViewModel.selectImage(viewModel.images.first(where: { $0.id != currentImg.id }) ?? currentImg)
                            }
                            focusedCanvas = viewModel.layoutMode == .single ? .primary : .secondary
                        }
                        viewModel.selectedTool = .pointer
                    }
                }
            }
            // MARK: - Right Sidebar
            Divider()
                .background(Color.black.opacity(0.6))

            // Ensure annotations map to the focused canvas as well
            DemoSidebar(
                viewModel: focusedCanvas == .primary ? viewModel : secondaryViewModel
            )
        }
        .frame(minWidth: 1240, minHeight: 700)
        .background(Color.dalxBackground)
        .ignoresSafeArea()
        .sheet(
            isPresented:
                $isExportPresented
        ) {

            ExportView(
                reportData:
                    makeExportReportData()
            )
        }
    }
    // MARK: - Private Methods

    @ViewBuilder
    private func edgeRulersOverlay() -> some View {
        ZStack {
            // Top Horizontal Ruler
            VStack(spacing: 0) {
                EdgeRulerView(
                    axis: .horizontal,
                    offset: viewModel.offset.width,
                    zoom: viewModel.zoom
                )
                Divider().background(Color.black.opacity(0.5))
                Spacer()
            }

            // Left Vertical Ruler
            HStack(spacing: 0) {
                EdgeRulerView(
                    axis: .vertical,
                    offset: viewModel.offset.height,
                    zoom: viewModel.zoom
                )
                Divider().background(Color.black.opacity(0.5))
                Spacer()
            }

            // Top-Left Corner Box
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Color(NSColor.windowBackgroundColor)
                        .frame(width: 24, height: 24)
                    Spacer()
                }
                Spacer()
            }
        }
    }

    private func makeExportReportData()
    -> ExportReportData {

        let viewModel = focusedCanvas == .primary ? self.viewModel : secondaryViewModel
        return Self.report(for: viewModel)
    }

    static func report(for viewModel: ViewerViewModel) -> ExportReportData {
        let findings = viewModel.layerManager.measurements.map { item in
            AIFinding(abnormality: item.name.replacingOccurrences(of: "_", with: " ").capitalized,
                      confidence: item.value.map { String(format: "%.3f", $0) + " " + (item.unit ?? "") } ?? "Withheld",
                      observation: item.reasonCode.replacingOccurrences(of: "_", with: " "))
        }
        return ExportReportData(
            caseName: DemoCases.catalog.first(where: { $0.0 == viewModel.selectedImage?.url.lastPathComponent })?.1 ?? "Demo",
            findings: findings,

            visualEvidenceImage: {
                guard let image = viewModel.selectedImage?.image else {
                    return nil
                }

                return AnnotatedImageRenderer.render(
                    image: image,
                    annotations: viewModel.annotations,
                    segmentationContours: viewModel.segmentationContours
                )
            }()
        )
    }
}
