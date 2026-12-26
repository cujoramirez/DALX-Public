//
//  ExportView.swift
//  DALX
//
//  Created by Carolyn Santana on 13/08/26.
//

//
//  ExportView.swift
//  DALX
//

import SwiftUI
import PDFKit

struct ExportView: View {

    // MARK: - Environment

    @Environment(\.dismiss)
    private var dismiss

    // MARK: - State

    @StateObject
    private var viewModel = ExportViewModel()

    @State
    private var showExportError = false

    // MARK: - Input

    let reportData: ExportReportData

    // MARK: - Init

    init(
        reportData: ExportReportData
    ) {
        self.reportData = reportData
    }

    // MARK: - Body

    var body: some View {

        VStack(
            spacing: 0
        ) {

            // MARK: Header

            HStack {

                Text("Export")
                    .font(
                        .system(
                            size: 14,
                            weight: .semibold
                        )
                    )

                Spacer()
            }
            .padding(.horizontal, 30)
            .frame(height: 52)

            Divider()

            // MARK: Preview

            VStack(
                alignment: .leading,
                spacing: 10
            ) {

                Text("Preview")
                    .font(
                        .system(
                            size: 15,
                            weight: .medium
                        )
                    )

                preview

                controls
            }
            .padding(.horizontal, 30)
            .padding(.top, 25)

            Spacer()

            // MARK: Actions

            HStack {

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .buttonStyle(.plain)

                Button("Export") {
                    viewModel.export()
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    viewModel.document == nil
                )
            }
            .padding(.horizontal, 30)
            .padding(.bottom, 24)
        }
        .frame(
            minWidth: 850,
            minHeight: 650
        )
        .background(
            Color(
                nsColor: .windowBackgroundColor
            )
        )
        .task {
            viewModel.prepare(
                reportData: reportData
            )
        }
        .onChange(
            of: viewModel.exportError
        ) { _, newValue in

            showExportError =
                newValue != nil
        }
        .alert(
            "Export Failed",
            isPresented: $showExportError
        ) {

            Button("OK") {
                viewModel.exportError = nil
            }

        } message: {

            Text(
                viewModel.exportError
                ?? "Unknown error."
            )
        }
    }

    // MARK: - Preview

    @ViewBuilder
    private var preview: some View {

        ZStack {

            RoundedRectangle(
                cornerRadius: 12
            )
            .fill(
                Color.white.opacity(0.04)
            )

            if let document = viewModel.document {

                ExportPreviewView(
                    document: document,
                    zoomScale: viewModel.zoomScale,
                    currentPage: $viewModel.currentPage
                )
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: 12
                    )
                )

            } else {

                VStack(
                    spacing: 10
                ) {

                    ProgressView()

                    Text("Preparing preview...")
                        .font(
                            .system(
                                size: 11
                            )
                        )
                        .foregroundStyle(
                            .secondary
                        )
                }
            }
        }
        .frame(
            maxWidth: .infinity
        )
        .frame(height: 450)
    }

    // MARK: - Controls

    private var controls: some View {

        HStack {

            Spacer()

            Text("Page:")
                .foregroundStyle(
                    .secondary
                )

            Text(
                "\(viewModel.currentPage)"
            )
            .frame(width: 30)

            Text(
                pageCountText
            )
            .foregroundStyle(
                .secondary
            )

            Divider()
                .frame(height: 16)

            // MARK: Zoom Out

            Button {

                viewModel.zoomOut()

            } label: {

                Image(
                    systemName:
                        "minus.magnifyingglass"
                )
            }
            .buttonStyle(.plain)

            // MARK: Zoom Value

            Text(
                zoomPercentageText
            )
            .frame(width: 42)

            // MARK: Zoom In

            Button {

                viewModel.zoomIn()

            } label: {

                Image(
                    systemName:
                        "plus.magnifyingglass"
                )
            }
            .buttonStyle(.plain)

            // MARK: Reset Zoom

            Button {

                viewModel.resetZoom()

            } label: {

                Image(
                    systemName:
                        "arrow.counterclockwise"
                )
            }
            .buttonStyle(.plain)

            Spacer()
        }
        .font(
            .system(
                size: 11
            )
        )
    }

    // MARK: - Computed Text

    private var pageCountText: String {

        let count = max(
            viewModel.pageCount,
            1
        )

        return "of \(count)"
    }

    private var zoomPercentageText: String {

        let percentage =
            Int(
                viewModel.zoomScale * 100
            )

        return "\(percentage)%"
    }
}
