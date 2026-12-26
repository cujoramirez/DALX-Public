//
//  LayerManager.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

import Foundation
import SwiftUI
import Combine

@MainActor
final class LayerManager: ObservableObject {

    // MARK: - Published Properties

    @Published var annotations: [Annotation] = []

    @Published var activeLayers: Set<String> = [
        "Aortic enlargement",
        "Atelectasis",
        "Calcification",
        "Cardiomegaly",
        "Consolidation",
        "ILD",
        "Infiltration",
        "Lung Opacity",
        "Nodule/Mass",
        "Other lesion",
        "Pleural effusion",
        "Pleural thickening",
        "Pneumothorax",
        "Pulmonary fibrosis"
    ]

    @Published var hiddenAnnotationIDs: Set<UUID> = []

    @Published var segmentationContours:
        [String: [[Double]]] = [:]

    @Published var activeSegmentationLayers:
        Set<String> = [
            "Lung Right",
            "Lung Left",
            "Heart"
        ]

    // MARK: - Visualization & Audit Filters State

    @Published var showAllAnnotations: Bool = true
    @Published var showBoundingBoxes: Bool = true
    @Published var showSegmentation: Bool = true
    @Published var showLabels: Bool = true

    @Published var showConfirmedFilter: Bool = true
    @Published var showUnconfirmedFilter: Bool = true
    @Published var showExploratoryFilter: Bool = false

    // MARK: - Measurement Engine Output

    @Published var measurements: [Measurement] = []
    @Published var qc: QC? = nil
    @Published var globalScreen: GlobalScreen? = nil
    @Published var summary: String? = nil
    @Published var summaryLoading: Bool = false
    @Published var lastAnalysisElapsedSeconds: Double? = nil

    @Published var segmentationOpacity: Double = 0.05

    @Published var expandedReasoningID: UUID? = nil

    func toggleReasoningExpanded(_ id: UUID) {
        withAnimation(.easeInOut(duration: 0.22)) {
            expandedReasoningID = (expandedReasoningID == id) ? nil : id
        }
    }

    @Published var selectedFindingID: UUID? = nil
    @Published var hoveredFindingID: UUID? = nil

    @Published var focusFinding: Bool = false

    @Published var reportLines: [String] = []

    // MARK: - Services

    private let findingsParser: FindingsParserService
    private var summaryGeneration = 0

    // MARK: - Init

    init(findingsParser: FindingsParserService? = nil) {
        self.findingsParser = findingsParser ?? FindingsParserService()
    }

    // MARK: - Computed Properties

    var availableLayers: [String] {

        let defaultLayers = [
            "Aortic enlargement",
            "Atelectasis",
            "Calcification",
            "Cardiomegaly",
            "Consolidation",
            "ILD",
            "Infiltration",
            "Lung Opacity",
            "Nodule/Mass",
            "Other lesion",
            "Pleural effusion",
            "Pleural thickening",
            "Pneumothorax",
            "Pulmonary fibrosis"
        ]

        let annotationLayers =
            Set(
                annotations.map {
                    $0.layerName
                }
            )

        var result = defaultLayers

        for layer in annotationLayers {
            if !result.contains(layer) {
                result.append(layer)
            }
        }

        // Segmentation layers
        let segmentationLayers = [
            "Lung Right",
            "Lung Left",
            "Heart"
        ]

        for layer in segmentationLayers {
            if !result.contains(layer) {
                result.append(layer)
            }
        }

        return result
    }

    var confirmedAnnotations: [Annotation] {
        annotations.filter { !$0.isExploratory && $0.verdict == "confirmed" }
    }

    var neverAuditedAnnotations: [Annotation] {
        annotations.filter { !$0.isExploratory && $0.verdict == nil }
    }

    var unconfirmedAnnotations: [Annotation] {
        annotations.filter { !$0.isExploratory && $0.verdict == "unconfirmed" }
    }

    var exploratoryAnnotations: [Annotation] {
        annotations.filter { $0.isExploratory }
    }

    var confirmedCount: Int {
        confirmedAnnotations.count
    }

    var neverAuditedCount: Int {
        neverAuditedAnnotations.count
    }

    var unconfirmedCount: Int {
        unconfirmedAnnotations.count
    }

    var exploratoryCount: Int {
        exploratoryAnnotations.count
    }

    var visibleAnnotations: [Annotation] {
        annotations.filter { isLayerActive($0.layerName) }
    }

    var filteredAnnotations: [Annotation] {
        annotations.filter { isAnnotationVisibleOnCanvas($0) }
    }

    var visibleAnnotationsOnCanvas: [Annotation] {
        guard showAllAnnotations else { return [] }
        return annotations.filter { isAnnotationVisibleOnCanvas($0) }
    }

    func isAnnotationVisibleOnCanvas(_ annotation: Annotation) -> Bool {
        guard showAllAnnotations else { return false }
        guard isLayerActive(annotation.layerName) else { return false }
        guard isAnnotationVisible(annotation.id) else { return false }

        if annotation.isExploratory {
            return showExploratoryFilter
        }
        return annotation.verdict == "unconfirmed" ? showUnconfirmedFilter : showConfirmedFilter
    }

    var selectedFinding: Annotation? {
        guard let selectedFindingID else {
            return nil
        }

        return annotations.first {
            $0.id == selectedFindingID
        }
    }

    var selectedFindingIndex: Int? {
        guard let selectedFindingID else {
            return nil
        }

        return filteredAnnotations.firstIndex {
            $0.id == selectedFindingID
        }
    }

    // MARK: - Layer Toggle Actions

    func toggleLayer(_ layer: String) {
        if let existing = activeLayers.first(where: { $0.caseInsensitiveCompare(layer) == .orderedSame }) {
            activeLayers.remove(existing)
        } else {
            activeLayers.insert(layer)
        }
    }

    func isLayerActive(_ layer: String) -> Bool {
        return activeLayers.contains { $0.caseInsensitiveCompare(layer) == .orderedSame }
    }

    func toggleSegmentationLayer(_ layer: String) {

        if let existing =
            activeSegmentationLayers.first(
                where: {
                    $0.caseInsensitiveCompare(layer) == .orderedSame
                }
            ) {

            activeSegmentationLayers.remove(existing)

        } else {

            activeSegmentationLayers.insert(layer)
        }
    }

    func isSegmentationLayerActive(_ layer: String) -> Bool {

        return activeSegmentationLayers.contains {
            $0.caseInsensitiveCompare(layer) == .orderedSame
        }
    }

    // MARK: - Finding Selection

    func selectFinding(_ id: UUID?) {
        // The focus dim mask covers the whole radiograph, so snapping it in and
        // out is the single most jarring transition in the viewer -- animating
        // the state change here covers every caller (canvas tap, sidebar row,
        // the prev/next pager) rather than each one remembering to.
        withAnimation(.easeInOut(duration: 0.22)) {
            selectedFindingID = id

            if let id {
                focusFinding = true
                hoveredFindingID = id
            } else {
                focusFinding = false
                hoveredFindingID = nil
            }
        }
    }

    /// Deliberately NOT wrapped in withAnimation.
    ///
    /// hiddenAnnotationIDs feeds row opacity, canvas box visibility and the
    /// section predicates, so animating the set change made SwiftUI animate
    /// layout for the entire sidebar ScrollView at once. When the content
    /// height moved, the scroll offset was re-clamped mid-animation -- which is
    /// the "toggle an overlay and get teleported to the top/bottom of the
    /// sidebar" jump. The individual views animate their own opacity locally
    /// instead, which is the only thing that should have been animating.
    func toggleAnnotationVisibility(_ id: UUID) {
        if hiddenAnnotationIDs.contains(id) {
            hiddenAnnotationIDs.remove(id)
        } else {
            hiddenAnnotationIDs.insert(id)
        }
    }

    func isAnnotationVisible(_ id: UUID) -> Bool {
        !hiddenAnnotationIDs.contains(id)
    }

    func previousFinding() {
        guard !filteredAnnotations.isEmpty else {
            return
        }

        guard let currentIndex = selectedFindingIndex else {
            selectFinding(filteredAnnotations.first?.id)
            return
        }

        let previousIndex =
            currentIndex > 0
            ? currentIndex - 1
            : filteredAnnotations.count - 1

        selectFinding(
            filteredAnnotations[previousIndex].id
        )
    }

    func nextFinding() {
        guard !filteredAnnotations.isEmpty else {
            return
        }

        guard let currentIndex = selectedFindingIndex else {
            selectFinding(filteredAnnotations.first?.id)
            return
        }

        let nextIndex =
            currentIndex < filteredAnnotations.count - 1
            ? currentIndex + 1
            : 0

        selectFinding(
            filteredAnnotations[nextIndex].id
        )
    }

    // MARK: - Visualization Actions

    func setAllOverlays(_ isOn: Bool) {
        showAllAnnotations = isOn
        showBoundingBoxes = isOn
        showSegmentation = isOn
        showLabels = isOn
    }

    func setBoundingBoxVisibility(_ isOn: Bool) {
        showBoundingBoxes = isOn
        showLabels = isOn
    }

    var allOverlaysAreOn: Bool {
        showBoundingBoxes &&
        showSegmentation &&
        showLabels
    }

    // MARK: - JSON Loading

    func clearAIResults() {
        annotations = []
        reportLines = []
        activeLayers = []

        segmentationContours = [:]

        activeSegmentationLayers = [
            "Lung Right",
            "Lung Left",
            "Heart"
        ]

        measurements = []
        qc = nil
        globalScreen = nil
        summary = nil
        summaryLoading = false
        summaryGeneration += 1
        lastAnalysisElapsedSeconds = nil

        selectedFindingID = nil
        hoveredFindingID = nil
        focusFinding = false
    }

    func loadFindingsJSON(
        data: Data,
        imageSize: CGSize? = nil
    ) throws {

        let parsed =
            try findingsParser.parseJSON(
                data: data,
                imageSize: imageSize
            )
        apply(parsed)
    }

    private func apply(_ parsed: ParsedFindings) {

        self.annotations = parsed.annotations

        self.activeLayers =
            Set(
                parsed.annotations.map {
                    $0.layerName
                }
            )

        self.reportLines = parsed.reportLines

        self.segmentationContours = parsed.contours

        self.activeSegmentationLayers =
            Set(
                parsed.contours.keys.map {
                    segmentationDisplayName($0)
                }
            )

        self.measurements = parsed.measurements
        self.qc = parsed.qc
        self.globalScreen = parsed.globalScreen
        self.summary = nil
        self.summaryLoading = false
        self.summaryGeneration += 1
    }

    private func segmentationDisplayName(
        _ key: String
    ) -> String {

        switch key.lowercased() {

        case "lung_right":
            return "Lung Right"

        case "lung_left":
            return "Lung Left"

        case "heart":
            return "Heart"

        default:
            return key
                .replacingOccurrences(
                    of: "_",
                    with: " "
                )
                .capitalized
        }
    }
}
