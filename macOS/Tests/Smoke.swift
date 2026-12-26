import SwiftUI
import PDFKit

@main
struct ViewerChecks {
    @MainActor static func main() throws {
        let vm = ViewerViewModel()
        vm.loadExamples()
        precondition(vm.demoError == nil && vm.images.count == 6)
        let reasons = ["OK", "OK", "SEG_STRUCTURE_NOT_FOUND", "PRECON_VIEW_NOT_PA",
                       "PRECON_ROTATION_EXCEEDS_LIMIT", "PRECON_RUN_ABSTAINED"]
        for (i, image) in vm.images.enumerated() {
            vm.selectImage(image)
            let results = vm.layerManager.measurements
            precondition(image.image?.size == CGSize(width: 1600, height: 2000))
            precondition(results.count == 12 && results[0].reasonCode == reasons[i])
            precondition(results[0].value == (i < 2 ? 0.4 : nil))
            precondition(results.allSatisfy { ($0.status == "ok") == ($0.value != nil) })
            precondition(vm.segmentationContours.count == (i == 5 ? 0 : 3))
            if i == 0 {
                vm.toggleSegmentationLayer("Heart")
                precondition(!vm.isSegmentationLayerActive("Heart"))
                vm.toggleSegmentationLayer("Heart")
            }
            let url = try PDFExportService.shared.generatePDF(from: ViewerView.report(for: vm))
            defer { try? FileManager.default.removeItem(at: url) }
            guard let pdf = PDFDocument(url: url), let text = pdf.string else {
                fatalError("Unable to read synthetic export")
            }
            precondition(pdf.pageCount == 2 && text.contains("Synthetic geometry"))
            precondition(text.contains("Cardiothoracic Ratio") && text.contains("Hemithorax Area Left"))
            if i == 1 { precondition(text.contains("Withheld") && text.contains("0.400")) }
            print(image.name, results[0].reasonCode)
        }
    }
}
