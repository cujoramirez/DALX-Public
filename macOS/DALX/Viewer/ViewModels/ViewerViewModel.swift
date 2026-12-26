//
//  ViewerViewModel.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

import Foundation
import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers

@MainActor
final class ViewerViewModel: ObservableObject {
    // MARK: - Images

    @Published var images: [MedicalImage] = []
    @Published var selectedImageID: UUID?

    @Published var selectedImageIDs: Set<UUID> = []

    // MARK: - Toolbox

    @Published var selectedTool: ViewerTool = .pointer

    // EdgeRuler Param
    @Published var offset: CGSize = .zero
    @Published var lastOffset: CGSize = .zero

    // Meassurement tool caching var
    @Published var measurementCache: [UUID: [MeasurementLine]] = [:]

    // MARK: - Window / Level State
    // SwiftUI uses 0.0 for normal brightness, and 1.0 for normal contrast
    @Published var brightness: Double = 0.0
    @Published var contrast: Double = 1.0

    // To calculate the drag deltas smoothly
    @Published var lastBrightness: Double = 0.0
    @Published var lastContrast: Double = 1.0

    // MARK: - Viewer State

    @Published var zoom: CGFloat = 1.0

    @Published var rotation: Angle = .zero

    @Published var showAnnotations: Bool = true
    @Published var hoveredAnnotationID: UUID? = nil

    // MARK: - Layout

    @Published var isSplitHorizontal: Bool = false

    @Published var isSplitVertical: Bool = false

    // MARK: - Layer Manager

    @Published var layerManager: LayerManager

    var annotations: [Annotation] { layerManager.annotations }
    var activeLayers: Set<String> { layerManager.activeLayers }
    var reportLines: [String] { layerManager.reportLines }
    var availableLayers: [String] { layerManager.availableLayers }

    var segmentationContours: [String: [[Double]]] {
        layerManager.segmentationContours
    }

    var activeSegmentationLayers: Set<String> {
        layerManager.activeSegmentationLayers
    }

    func toggleSegmentationLayer(_ layer: String) {
        layerManager.toggleSegmentationLayer(layer)
    }

    func isSegmentationLayerActive(_ layer: String) -> Bool {
        layerManager.isSegmentationLayerActive(layer)
    }

    func toggleLayer(_ layer: String) {
        layerManager.toggleLayer(layer)
    }

    func isLayerActive(_ layer: String) -> Bool {
        layerManager.isLayerActive(layer)
    }

    private var cancellables = Set<AnyCancellable>()
    @Published var demoError: String?

    init() {
        layerManager = LayerManager()
        layerManager.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }.store(in: &cancellables)
    }

    func loadExamples() {
        do {
            let examples = try DemoCases.make()
            images = examples.map { $0.0 }
            aiDataCache = Dictionary(uniqueKeysWithValues: examples.map { ($0.0.id, $0.1) })
            measurementCache.removeAll()
            roiCache.removeAll()
            if let first = images.first { selectImage(first) }
        } catch { demoError = error.localizedDescription }
    }

    // MARK: - Selected Image

    var selectedImage: MedicalImage? {

        guard let selectedImageID else {
            return images.first
        }

        return images.first {
            $0.id == selectedImageID
        }
    }

    func selectImage(_ image: MedicalImage) {
        selectedImageID = image.id
        selectedImageIDs = [image.id]
        resetViewer()
        layerManager.clearAIResults()
        guard let data = aiDataCache[image.id] else { return }
        do {
            try layerManager.loadFindingsJSON(data: data, imageSize: image.image?.size)
            demoError = nil
        } catch { demoError = error.localizedDescription }
    }
    func toggleImageSelection(
        _ image: MedicalImage
    ) {
        if selectedImageIDs.contains(image.id) {
            selectedImageIDs.remove(image.id)
        } else {
            selectedImageIDs.insert(image.id)
        }
    }

    func selectImageForContextMenu(
        _ image: MedicalImage
    ) {
        if !selectedImageIDs.contains(image.id) {
            selectedImageIDs = [image.id]
        }

        selectedImageID = image.id
    }

    func clearImageSelection() {
        selectedImageIDs.removeAll()
    }

    // MARK: - Delete Images

    func deleteSelectedImages() {
        guard !selectedImageIDs.isEmpty else {
            return
        }

        let deletedIDs = selectedImageIDs

        images.removeAll { image in
            deletedIDs.contains(image.id)
        }

        // Clean up measurement cache and AI cache
        for id in deletedIDs {
            measurementCache.removeValue(forKey: id)
            roiCache.removeValue(forKey: id)
            aiDataCache.removeValue(forKey: id)

        }
        selectedImageIDs.removeAll()
        if let next = selectedImage ?? images.first { selectImage(next) }
        else { selectedImageID = nil; layerManager.clearAIResults() }
    }

    func renameImage(_ image: MedicalImage, to newName: String) {
        let title = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, let index = images.firstIndex(where: { $0.id == image.id }) else { return }
        images[index].name = title
    }
    // MARK: - Toolbox

    func selectTool(_ tool: ViewerTool) {

        selectedTool = tool

        switch tool {

        case .zoomIn:
            zoomIn()

        case .zoomOut:
            zoomOut()

        case .roi:
            rotate()

        case .layers:
            showAnnotations.toggle()

        case .splitHorizontal:
            isSplitHorizontal.toggle()
            isSplitVertical = false

        case .splitVertical:
            isSplitVertical.toggle()
            isSplitHorizontal = false

        case .download:
            exportCurrentImage()

        case .pointer,
                .pan,
                .measurement,
                .windowLevel:
            break
        case .fitReset:
            return
        }
    }

    // MARK: - ToolBox - Caches
    @Published var roiCache: [UUID: [ROIRectangle]] = [:]
    @Published var aiDataCache: [UUID: Data] = [:] // Cache untuk menyimpan raw JSON Data per gambar

    // MARK: - Actions
    func resetState(for imageId: UUID) {
        // Reset View Transformations
        zoom = 1.0
        offset = .zero
        lastOffset = .zero

        // Reset Window / Level
        brightness = 0.0
        lastBrightness = 0.0
        contrast = 1.0
        lastContrast = 1.0

        // Clear all measurements and ROIs for this specific image
        measurementCache[imageId]?.removeAll()
        roiCache[imageId]?.removeAll()

        // Revert to the default tool
        selectedTool = .pointer
    }

    // MARK: - Zoom

    func zoomIn() {

        zoom = min(
            zoom + 0.1,
            5.0
        )
    }

    func zoomOut() {

        zoom = max(
            zoom - 0.1,
            0.1
        )
    }

    func setZoom(_ value: CGFloat) {

        zoom = min(
            max(value, 0.1),
            5.0
        )
    }

    func resetZoom() {

        zoom = 1.0
    }

    // MARK: - Rotation

    func rotate() {

        rotation += .degrees(90)
    }

    // MARK: - Reset

    func resetViewer() {

        zoom = 1.0
        rotation = .zero
        selectedTool = .pointer
    }

    // MARK: - View Layout State
    enum LayoutMode {
        case single
        case splitHorizontal // Side-by-side
        case splitVertical   // Top-and-bottom
    }

    @Published var layoutMode: LayoutMode = .single

    // MARK: - Export

    private func exportCurrentImage() {

        guard let image = selectedImage?.image else {
            return
        }

        let panel = NSSavePanel()

        panel.allowedContentTypes = [.png]

        panel.nameFieldStringValue = "DALX-image.png"

        guard panel.runModal() == .OK,
              let url = panel.url
        else {
            return
        }

        guard
            let tiffData = image.tiffRepresentation,
            let bitmapImage = NSBitmapImageRep(
                data: tiffData
            ),
            let pngData = bitmapImage.representation(
                using: .png,
                properties: [:]
            )
        else {
            return
        }

        do {

            try pngData.write(
                to: url
            )

        } catch {

            print(
                "Export failed:",
                error.localizedDescription
            )
        }
    }
}
