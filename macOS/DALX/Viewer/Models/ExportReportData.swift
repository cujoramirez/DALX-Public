//
//  ExportReportData.swift
//  DALX
//
//  Created by Carolyn Santana on 13/08/26.
//

import Foundation
import AppKit

struct ExportReportData {

    let caseName: String
    let findings: [AIFinding]

    /// Synthetic canvas rendered by the viewer
    /// and used on the Visual Evidence page.
    let visualEvidenceImage: NSImage?

    init(
        caseName: String,
        findings: [AIFinding] = [],
        visualEvidenceImage: NSImage? = nil
    ) {
        self.caseName = caseName
        self.findings = findings
        self.visualEvidenceImage = visualEvidenceImage
    }
}
