//
//  PDFExportService.swift
//  DALX
//
//  Created by Carolyn Santana on 13/08/26.
//

import Foundation
import AppKit
import PDFKit

final class PDFExportService {

    // MARK: - Singleton

    static let shared = PDFExportService()

    private init() {}

    // MARK: - Constants

    private let pageWidth: CGFloat = 595
    private let pageHeight: CGFloat = 842
    private let margin: CGFloat = 50

    // MARK: - Generate PDF

    func generatePDF(
        from reportData: ExportReportData
    ) throws -> URL {

        let findings = reportData.findings

        let fileName = "DALX_Report_" + UUID().uuidString + ".pdf"

        let outputURL =
            FileManager.default.temporaryDirectory
                .appendingPathComponent(fileName)

        let data = NSMutableData()

        guard let consumer = CGDataConsumer(
            data: data
        ) else {
            throw PDFExportServiceError.contextCreationFailed
        }

        var mediaBox = CGRect(
            x: 0,
            y: 0,
            width: pageWidth,
            height: pageHeight
        )

        guard let context = CGContext(
            consumer: consumer,
            mediaBox: &mediaBox,
            nil
        ) else {
            throw PDFExportServiceError.contextCreationFailed
        }

        drawReport(
            context: context,
            caseName: reportData.caseName,
            findings: findings,
            visualEvidenceImage:
                reportData.visualEvidenceImage
        )

        context.closePDF()

        try data.write(
            to: outputURL
        )

        guard
            let document = PDFDocument(
                url: outputURL
            ),
            document.pageCount > 0
        else {
            throw PDFExportServiceError.invalidPDF
        }

        return outputURL
    }

    // MARK: - Report

    private func drawReport(
        context: CGContext,
        caseName: String,
        findings: [AIFinding],
        visualEvidenceImage: NSImage?
    ) {

        // =====================================================
        // PAGE 1
        // =====================================================

        context.beginPDFPage(nil)

        let pageGraphicsContext =
            NSGraphicsContext(
                cgContext: context,
                flipped: false
            )

        NSGraphicsContext.saveGraphicsState()

        NSGraphicsContext.current =
            pageGraphicsContext

        var cursorY =
            pageHeight - margin

        drawHeader(
            caseName: caseName,
            context: context,
            cursorY: &cursorY
        )

        cursorY -= 24

        drawFindingsTable(
            context: context,
            findings: findings,
            cursorY: &cursorY
        )

        drawFooter(
            context: context
        )

        NSGraphicsContext.restoreGraphicsState()

        context.endPDFPage()

        // =====================================================
        // PAGE 2
        // =====================================================

        context.beginPDFPage(nil)

        let pageGraphicsContext2 =
            NSGraphicsContext(
                cgContext: context,
                flipped: false
            )

        NSGraphicsContext.saveGraphicsState()

        NSGraphicsContext.current =
            pageGraphicsContext2

        cursorY =
            pageHeight - margin

        drawHeader(
            caseName: caseName,
            context: context,
            cursorY: &cursorY
        )

        cursorY -= 28

        drawVisualEvidence(
            context: context,
            image: visualEvidenceImage,
            cursorY: &cursorY
        )

        drawFooter(
            context: context
        )

        NSGraphicsContext.restoreGraphicsState()

        context.endPDFPage()
    }

    // MARK: - Header

    private func drawHeader(
        caseName: String,
        context: CGContext,
        cursorY: inout CGFloat
    ) {

        // Logo Header

        let logoSize: CGFloat = 44

        if let logo = loadLogo() {

            let logoRect = CGRect(
                x: margin,
                y: cursorY - logoSize,
                width: logoSize,
                height: logoSize
            )

            drawImage(
                logo,
                in: logoRect
            )

        } else {

            drawText(
                "DALX",
                in: CGRect(
                    x: margin,
                    y: cursorY - 28,
                    width: 80,
                    height: 28
                ),
                font: .systemFont(
                    ofSize: 22,
                    weight: .bold
                ),
                color: .black
            )
        }

        cursorY -= (logoSize + 14)

        // Research use only

        drawText(
            "Research Use Only",
            in: CGRect(
                x: margin,
                y: cursorY - 16,
                width: pageWidth - margin * 2,
                height: 16
            ),
            font: .systemFont(
                ofSize: 9,
                weight: .semibold
            ),
            color: .darkGray
        )

        cursorY -= 22

        let disclaimer = """
        All measurements come from generated shapes. No patient images or model predictions are included.
        This system is not intended for clinical diagnosis or medical decision-making.
        Results may contain errors and must not be used as a substitute for professional medical judgment.
        """

        let disclaimerRect = CGRect(
            x: margin,
            y: cursorY - 42,
            width: pageWidth - margin * 2,
            height: 42
        )

        drawWrappedText(
            disclaimer,
            in: disclaimerRect,
            font: .systemFont(
                ofSize: 8
            ),
            color: .darkGray,
            lineSpacing: 2
        )

        cursorY -= 54

        drawText(
            "Synthetic geometry · \(caseName)",
            in: CGRect(
                x: margin,
                y: cursorY - 24,
                width: pageWidth - margin * 2,
                height: 24
            ),
            font: .systemFont(
                ofSize: 16,
                weight: .bold
            ),
            color: .black
        )

        cursorY -= 36

        drawLine(
            context: context,
            y: cursorY
        )
    }

    // MARK: - Findings Table

    private func drawFindingsTable(
        context: CGContext,
        findings: [AIFinding],
        cursorY: inout CGFloat
    ) {

        let tableWidth =
            pageWidth - margin * 2

        let abnormalityWidth: CGFloat = 156
        let confidenceWidth: CGFloat = 94

        let observationWidth =
            tableWidth
            - abnormalityWidth
            - confidenceWidth

        let headerHeight: CGFloat = 25
        let minimumRowHeight: CGFloat = 30
        let cellPadding: CGFloat = 12

        let tableX = margin

        // Header

        let headerRect = CGRect(
            x: tableX,
            y: cursorY - headerHeight,
            width: tableWidth,
            height: headerHeight
        )

        drawTableCell(
            context: context,
            rect: CGRect(
                x: tableX,
                y: headerRect.minY,
                width: abnormalityWidth,
                height: headerHeight
            ),
            text: "MEASUREMENT",
            font: .systemFont(
                ofSize: 8,
                weight: .bold
            ),
            fillColor: .lightGray
        )

        drawTableCell(
            context: context,
            rect: CGRect(
                x: tableX + abnormalityWidth,
                y: headerRect.minY,
                width: confidenceWidth,
                height: headerHeight
            ),
            text: "VALUE",
            font: .systemFont(
                ofSize: 8,
                weight: .bold
            ),
            fillColor: .lightGray
        )

        drawTableCell(
            context: context,
            rect: CGRect(
                x: tableX
                    + abnormalityWidth
                    + confidenceWidth,
                y: headerRect.minY,
                width: observationWidth,
                height: headerHeight
            ),
            text: "STATUS",
            font: .systemFont(
                ofSize: 8,
                weight: .bold
            ),
            fillColor: .lightGray
        )

        cursorY -= headerHeight

        // Rows

        for finding in findings {

            // Calculate how much vertical space the observation needs
            let observationFont = NSFont.systemFont(ofSize: 8)

            let observationTextRect =
                NSString(string: finding.observation).boundingRect(
                    with: CGSize(
                        width: observationWidth - cellPadding,
                        height: .greatestFiniteMagnitude
                    ),
                    options: [
                        .usesLineFragmentOrigin,
                        .usesFontLeading
                    ],
                    attributes: [
                        .font: observationFont
                    ]
                )

            let rowHeight = max(
                minimumRowHeight,
                ceil(observationTextRect.height) + cellPadding
            )

            let rowRect = CGRect(
                x: tableX,
                y: cursorY - rowHeight,
                width: tableWidth,
                height: rowHeight
            )

            // Abnormality
            drawTableCell(
                context: context,
                rect: CGRect(
                    x: tableX,
                    y: rowRect.minY,
                    width: abnormalityWidth,
                    height: rowHeight
                ),
                text: finding.abnormality,
                font: .systemFont(ofSize: 8),
                fillColor: .white
            )

            // Confidence
            drawTableCell(
                context: context,
                rect: CGRect(
                    x: tableX + abnormalityWidth,
                    y: rowRect.minY,
                    width: confidenceWidth,
                    height: rowHeight
                ),
                text: finding.confidence,
                font: .systemFont(ofSize: 8),
                fillColor: .white
            )

            // Observation
            drawTableCell(
                context: context,
                rect: CGRect(
                    x: tableX
                        + abnormalityWidth
                        + confidenceWidth,
                    y: rowRect.minY,
                    width: observationWidth,
                    height: rowHeight
                ),
                text: finding.observation,
                font: observationFont,
                fillColor: .white,
                multiline: true
            )

            cursorY -= rowHeight
        }
    }

    // MARK: - Visual Evidence

    private func drawVisualEvidence(
        context: CGContext,
        image: NSImage?,
        cursorY: inout CGFloat
    ) {

        drawText(
            "SYNTHETIC CONTOURS",
            in: CGRect(
                x: margin,
                y: cursorY - 24,
                width: pageWidth - margin * 2,
                height: 24
            ),
            font: .systemFont(
                ofSize: 16,
                weight: .bold
            ),
            color: .black
        )

        cursorY -= 34

        let description = """
        We use generated ellipses to avoid redistributing restricted radiographs. This demo tests geometry only.
        """

        drawWrappedText(
            description,
            in: CGRect(
                x: margin,
                y: cursorY - 32,
                width: pageWidth - margin * 2,
                height: 32
            ),
            font: .systemFont(
                ofSize: 8
            ),
            color: .darkGray,
            lineSpacing: 2
        )

        cursorY -= 50

        let imageRect = CGRect(
            x: margin,
            y: 140,
            width: pageWidth - margin * 2,
            height: 400
        )

        if let image {
            let fittedRect = aspectFitRect(
                image: image,
                inside: imageRect
            )


            drawImage(
                image,
                in: fittedRect
            )

        } else {
            print("PDFExportService: visualEvidenceImage is NIL")

            drawPlaceholder(
                context: context,
                in: imageRect
            )
        }
    }

    // MARK: - Footer

    private func drawFooter(
        context: CGContext
    ) {

        let footerY: CGFloat = 38

        drawLine(
            context: context,
            y: footerY + 18
        )

        drawText(
            "Research Use Only — Not for Clinical Use.",
            in: CGRect(
                x: margin,
                y: footerY,
                width: 300,
                height: 14
            ),
            font: .systemFont(
                ofSize: 7,
                weight: .semibold
            ),
            color: .darkGray
        )

        drawText(
            "DALX",
            in: CGRect(
                x: pageWidth - margin - 60,
                y: footerY,
                width: 60,
                height: 14
            ),
            font: .systemFont(
                ofSize: 7,
                weight: .bold
            ),
            color: .darkGray,
            alignment: .right
        )
    }

    // MARK: - Table Cell

    private func drawTableCell(
        context: CGContext,
        rect: CGRect,
        text: String,
        font: NSFont,
        fillColor: NSColor,
        multiline: Bool = false
    ) {

        context.saveGState()

        fillColor.setFill()

        context.fill(rect)

        NSColor.gray.setStroke()

        context.setLineWidth(0.5)

        context.stroke(rect)

        context.restoreGState()

        let textRect = rect.insetBy(
            dx: 6,
            dy: 6
        )

        drawWrappedText(
            text,
            in: textRect,
            font: font,
            color: .black,
            lineSpacing: multiline ? 1 : 0
        )
    }

    // MARK: - Placeholder

    private func drawPlaceholder(
        context: CGContext,
        in rect: CGRect
    ) {

        context.saveGState()

        context.setFillColor(
            NSColor(
                white: 0.94,
                alpha: 1
            ).cgColor
        )

        context.fill(rect)

        context.restoreGState()

        drawText(
            "Synthetic contours",
            in: rect,
            font: .systemFont(
                ofSize: 11,
                weight: .medium
            ),
            color: .gray,
            alignment: .center
        )
    }

    // MARK: - Image

    private func drawImage(
        _ image: NSImage,
        in rect: CGRect
    ) {
        guard image.size.width > 0,
              image.size.height > 0,
              rect.width > 0,
              rect.height > 0
        else {
            return
        }

        image.draw(
            in: rect,
            from: NSRect(
                origin: .zero,
                size: image.size
            ),
            operation: .sourceOver,
            fraction: 1.0
        )
    }

    private func aspectFitRect(
        image: NSImage,
        inside rect: CGRect
    ) -> CGRect {

        let imageSize =
            image.size

        guard
            imageSize.width > 0,
            imageSize.height > 0
        else {
            return rect
        }

        let scale = min(
            rect.width / imageSize.width,
            rect.height / imageSize.height
        )

        let width =
            imageSize.width * scale

        let height =
            imageSize.height * scale

        return CGRect(
            x: rect.midX - width / 2,
            y: rect.midY - height / 2,
            width: width,
            height: height
        )
    }

    // MARK: - Text

    private func drawText(
        _ text: String,
        in rect: CGRect,
        font: NSFont,
        color: NSColor,
        alignment: NSTextAlignment = .left
    ) {

        let attributes: [
            NSAttributedString.Key: Any
        ] = [

            .font: font,

            .foregroundColor: color,

            .paragraphStyle:
                paragraphStyle(
                    alignment: alignment
                )
        ]

        text.draw(
            in: rect,
            withAttributes: attributes
        )
    }

    private func drawWrappedText(
        _ text: String,
        in rect: CGRect,
        font: NSFont,
        color: NSColor,
        lineSpacing: CGFloat
    ) {

        let style =
            NSMutableParagraphStyle()

        style.lineSpacing =
            lineSpacing

        style.alignment = .left

        style.lineBreakMode =
            .byWordWrapping

        let attributes: [
            NSAttributedString.Key: Any
        ] = [

            .font: font,

            .foregroundColor: color,

            .paragraphStyle: style
        ]

        text.draw(
            in: rect,
            withAttributes: attributes
        )
    }

    private func paragraphStyle(
        alignment: NSTextAlignment
    ) -> NSParagraphStyle {

        let style =
            NSMutableParagraphStyle()

        style.alignment =
            alignment

        return style
    }

    // MARK: - Line

    private func drawLine(
        context: CGContext,
        y: CGFloat
    ) {

        context.saveGState()

        context.setStrokeColor(
            NSColor.gray
                .withAlphaComponent(0.6)
                .cgColor
        )

        context.setLineWidth(0.5)

        context.move(
            to: CGPoint(
                x: margin,
                y: y
            )
        )

        context.addLine(
            to: CGPoint(
                x: pageWidth - margin,
                y: y
            )
        )

        context.strokePath()

        context.restoreGState()
    }

    // MARK: - Logo

    private func loadLogo() -> NSImage? {

        let possibleNames = [
            "logo",
            "DALXLogo",
            "DALX_Logo",
            "dalx_logo",
            "DALX"
        ]

        for name in possibleNames {

            if let image =
                NSImage(named: NSImage.Name(name)) {

                return image
            }
        }

        return nil
    }

    // MARK: - Confidence

}

// MARK: - Errors

enum PDFExportServiceError: LocalizedError {

    case contextCreationFailed
    case invalidPDF

    var errorDescription: String? {

        switch self {

        case .contextCreationFailed:

            return
                "The PDF drawing context could not be created."

        case .invalidPDF:

            return
                "The generated PDF could not be opened."
        }
    }
}
