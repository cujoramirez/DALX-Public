//
//  AnnotationOverlayView.swift
//  DALX
//

import SwiftUI

struct AnnotationOverlayView: View {

    @ObservedObject var viewModel: ViewerViewModel

    var visibleAnnotations: [Annotation] {
        viewModel.layerManager.visibleAnnotationsOnCanvas
    }

    var body: some View {

        GeometryReader { geometry in

            ZStack {
                Color.clear
                    .contentShape(Rectangle())
                    .allowsHitTesting(
                        viewModel.selectedTool == .pointer &&
                        viewModel.layerManager.selectedFindingID != nil
                    )
                    .onTapGesture {
                        viewModel.layerManager.selectFinding(nil)
                    }

                if viewModel.layerManager.focusFinding,
                   let selectedID =
                    viewModel.layerManager.selectedFindingID,
                   let selectedAnnotation =
                    visibleAnnotations.first(
                        where: { $0.id == selectedID }
                    ) {

                    let hoveredRect =
                        convertToScreenRect(
                            selectedAnnotation.rect,
                            in: geometry
                        )

                    Color.black
                        .opacity(0.65)
                        .mask(
                            ZStack {

                                Color.white

                                Rectangle()
                                    .frame(
                                        width: hoveredRect.width,
                                        height: hoveredRect.height
                                    )
                                    .position(
                                        x: hoveredRect.midX,
                                        y: hoveredRect.midY
                                    )
                                    .blendMode(
                                        .destinationOut
                                    )
                            }
                            .compositingGroup()
                        )
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }

                ForEach(visibleAnnotations) { annotation in

                    let rect =
                        convertToScreenRect(
                            annotation.rect,
                            in: geometry
                        )

                    let isHovered =
                        viewModel.hoveredAnnotationID == annotation.id

                    let isDimmed =
                        viewModel.hoveredAnnotationID != nil &&
                        !isHovered

                    AnnotationBox(
                        annotation: annotation,
                        isHovered: isHovered,
                        showBoundingBox:
                            viewModel.layerManager.showBoundingBoxes,
                        showLabel:
                            viewModel.layerManager.showLabels
                    )
                    .frame(
                        width: rect.width,
                        height: rect.height
                    )
                    .contentShape(Rectangle())
                    .onHover { hovering in

                        DispatchQueue.main.async {

                            if hovering {

                                viewModel.hoveredAnnotationID =
                                    annotation.id

                                viewModel.layerManager.hoveredFindingID =
                                    annotation.id

                            } else if
                                viewModel.hoveredAnnotationID ==
                                annotation.id {

                                viewModel.hoveredAnnotationID = nil

                                if viewModel.layerManager.hoveredFindingID ==
                                    annotation.id {

                                    viewModel.layerManager.hoveredFindingID =
                                        nil
                                }
                            }
                        }
                    }
                    .onTapGesture {
                        viewModel.layerManager.selectFinding(
                            annotation.id
                        )
                    }
                    .position(
                        x: rect.midX,
                        y: rect.midY
                    )
                    .opacity(
                        isDimmed ? 0.3 : 1.0
                    )
                    .animation(.easeOut(duration: 0.18), value: isDimmed)
                    .animation(.easeOut(duration: 0.18), value: isHovered)
                }
            }
        }
    }

    private func convertToScreenRect(
        _ rect: CGRect,
        in geometry: GeometryProxy
    ) -> CGRect {

        CGRect(
            x: rect.minX * geometry.size.width,
            y: rect.minY * geometry.size.height,
            width: rect.width * geometry.size.width,
            height: rect.height * geometry.size.height
        )
    }
}
