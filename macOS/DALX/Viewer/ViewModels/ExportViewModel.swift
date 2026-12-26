//
//  ExportViewModel.swift
//  DALX
//
//  Created by Carolyn Santana on 13/08/26.
//

import SwiftUI
import AppKit
import PDFKit
import Combine
import UniformTypeIdentifiers

@MainActor
final class ExportViewModel: ObservableObject {

    // MARK: - Published State

    @Published var document: PDFDocument?

    @Published var zoomScale: CGFloat = 1.0

    @Published var currentPage: Int = 1

    @Published var pageCount: Int = 1

    @Published var exportError: String?

    // MARK: - Private

    private var reportData:
        ExportReportData?

    // MARK: - Prepare

    func prepare(
        reportData: ExportReportData
    ) {

        self.reportData =
            reportData

        do {

            let pdfURL =
                try PDFExportService.shared.generatePDF(from: reportData)

            defer { try? FileManager.default.removeItem(at: pdfURL) }
            guard let pdfDocument = PDFDocument(data: try Data(contentsOf: pdfURL))
            else {

                throw ExportError
                    .invalidPDF
            }

            self.document =
                pdfDocument

            self.pageCount =
                max(
                    pdfDocument.pageCount,
                    1
                )

            self.currentPage = 1

            self.zoomScale = 1.0

        } catch {

            self.exportError =
                error.localizedDescription
        }
    }

    // MARK: - Export

    func export() {

        guard
            let reportData
        else {

            exportError =
                "No report data available."

            return
        }

        do {

            let pdfURL =
                try PDFExportService.shared.generatePDF(from: reportData)

            let panel =
                NSSavePanel()

            panel.title =
                "Export DALX Report"

            panel.nameFieldStringValue =
                "DALX_Report.pdf"

            panel.allowedContentTypes = [
                .pdf
            ]

            panel.canCreateDirectories =
                true

            panel.directoryURL =
                FileManager.default.urls(
                    for: .downloadsDirectory,
                    in: .userDomainMask
                ).first

            panel.begin { response in
                defer { try? FileManager.default.removeItem(at: pdfURL) }

                guard
                    response == .OK,
                    let destination =
                        panel.url
                else {
                    return
                }

                do {

                    try Data(contentsOf: pdfURL).write(to: destination, options: .atomic)
                } catch {

                    Task { @MainActor in

                        self.exportError =
                            error
                                .localizedDescription
                    }
                }
            }

        } catch {

            exportError =
                error.localizedDescription
        }
    }

    // MARK: - Zoom

    func zoomIn() {

        zoomScale =
            min(
                zoomScale + 0.1,
                3.0
            )
    }

    func zoomOut() {

        zoomScale =
            max(
                zoomScale - 0.1,
                0.5
            )
    }

    func resetZoom() {

        zoomScale = 1.0
    }

    // MARK: - Page

    func goToPage(
        _ page: Int
    ) {

        guard
            page >= 1,
            page <= pageCount
        else {
            return
        }

        currentPage =
            page
    }
}

// MARK: - Export Error

enum ExportError: LocalizedError {

    case invalidPDF

    var errorDescription: String? {

        switch self {

        case .invalidPDF:

            return
                "The generated PDF could not be opened."
        }
    }
}
