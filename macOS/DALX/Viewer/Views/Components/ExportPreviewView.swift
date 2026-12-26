//
//  ExportPreviewView.swift
//  DALX
//
//  Created by Carolyn Santana on 13/08/26.
//

//
//  ExportPreviewView.swift
//  DALX
//

import SwiftUI
import PDFKit

struct ExportPreviewView: NSViewRepresentable {

    let document: PDFDocument
    let zoomScale: CGFloat
    @Binding var currentPage: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(currentPage: $currentPage)
    }

    func makeNSView(context: Context) -> PDFView {
        let pdfView = PDFView()

        pdfView.document = document
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.displaysPageBreaks = true

        pdfView.backgroundColor = NSColor(
            calibratedWhite: 0.13,
            alpha: 1
        )

        context.coordinator.startObserving(pdfView)

        return pdfView
    }

    func updateNSView(
        _ pdfView: PDFView,
        context: Context
    ) {
        if pdfView.document !== document {
            pdfView.document = document
        }

        if zoomScale == 1.0 {
            pdfView.autoScales = true
        } else {
            pdfView.autoScales = false
            pdfView.scaleFactor = zoomScale
        }

        context.coordinator.updatePage(from: pdfView)
    }

    final class Coordinator {

        @Binding var currentPage: Int
        private var observer: NSObjectProtocol?

        init(currentPage: Binding<Int>) {
            self._currentPage = currentPage
        }

        func startObserving(_ pdfView: PDFView) {

            observer = NotificationCenter.default.addObserver(
                forName: Notification.Name.PDFViewPageChanged,
                object: pdfView,
                queue: .main
            ) { [weak self, weak pdfView] _ in

                guard
                    let self,
                    let pdfView,
                    let page = pdfView.currentPage,
                    let document = pdfView.document
                else {
                    return
                }

                let newPage = document.index(for: page) + 1
                if self.currentPage != newPage {
                    DispatchQueue.main.async {
                        self.currentPage = newPage
                    }
                }
            }

            updatePage(from: pdfView)
        }

        func updatePage(from pdfView: PDFView) {

            guard
                let page = pdfView.currentPage,
                let document = pdfView.document
            else {
                return
            }

            let newPage = document.index(for: page) + 1
            if currentPage != newPage {
                DispatchQueue.main.async { [weak self] in
                    self?.currentPage = newPage
                }
            }
        }

        deinit {
            if let observer {
                NotificationCenter.default.removeObserver(observer)
            }
        }
    }
}
