//
//  MeasurementRow.swift
//  DALX
//

import SwiftUI

struct MeasurementRow: View {

    let measurement: Measurement

    private var isOK: Bool { measurement.status == "ok" }

    private var displayName: String {
        measurement.name
            .replacingOccurrences(of: "_", with: " ")
            .capitalized
    }

    private var trailingText: String {
        if isOK, let value = measurement.value {
            let unit = measurement.unit ?? ""
            return "\(String(format: "%.3f", value)) \(unit)"
        }
        switch measurement.reasonCode {
        case "PRECON_SCALE_NOT_ABSOLUTE": return "Withheld · missing pixel spacing"
        case "MEASURE_OUT_OF_PHYSIO_RANGE": return "Withheld · outside geometry bounds"
        case "PRECON_RUN_ABSTAINED": return "Withheld · run skipped"
        case "PRECON_VIEW_NOT_PA": return "Withheld · requires PA projection"
        case "SEG_STRUCTURE_NOT_FOUND": return "Withheld · missing landmark"
        case "PRECON_ROTATION_EXCEEDS_LIMIT": return "Withheld · rotation flag"
        default: return measurement.reasonCode
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(displayName)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(isOK ? Color.white.opacity(0.9) : Color.white.opacity(0.74))

            Text(trailingText).help(measurement.reasonCode)
                .font(
                    .system(
                        size: 11,
                        weight: isOK ? .semibold : .regular,
                        design: isOK ? .monospaced : .default
                    )
                )
                .foregroundColor(isOK ? Color.white.opacity(0.9) : Color.white.opacity(0.74))
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 3)
    }
}
