//
//  EdgeRulerView.swift
//  DALX
//
//  Created by Teo Apriyandi on 11/08/26.
//

import SwiftUI

enum RulerAxis {
    case horizontal
    case vertical
}

struct EdgeRulerView: View {
    var axis: RulerAxis
    var offset: CGFloat
    var zoom: CGFloat

    var body: some View {
        Canvas { context, size in
            let isHorizontal = axis == .horizontal
            let length = isHorizontal ? size.width : size.height
            let thickness = isHorizontal ? size.height : size.width

            // 1. Calculate center points
            let screenCenter = length / 2
            let imageCenterOnScreen = screenCenter + offset

            // MARK: - Dynamic Scale Algorithm
            // 2. We want the numbers to always be roughly 100 physical screen pixels apart
            let targetScreenSpacing: CGFloat = 100
            let rawValueStep = targetScreenSpacing / zoom

            // 3. Snap the raw step to "nice" graphing intervals (10, 20, 50, 100, 200, 500...)
            let magnitude = pow(10, floor(log10(rawValueStep)))
            let normalized = rawValueStep / magnitude

            let niceMultiplier: CGFloat
            if normalized < 2.0 { niceMultiplier = 1 }
            else if normalized < 5.0 { niceMultiplier = 2 }
            else if normalized < 8.0 { niceMultiplier = 5 }
            else { niceMultiplier = 10 }

            // The step value where we will draw the Numbers (e.g., every 100)
            let majorValueStep = niceMultiplier * magnitude

            // The step value for the smaller lines in between (e.g., every 20)
            let minorDivisions: CGFloat = (niceMultiplier == 2) ? 4 : 5
            let minorValueStep = majorValueStep / minorDivisions

            // MARK: - Drawing Logic
            let minVisibleValue = -imageCenterOnScreen / zoom

            // Start drawing from the nearest minor interval
            let startValue = floor(minVisibleValue / minorValueStep) * minorValueStep
            var currentValue = startValue

            while true {
                let screenPos = (currentValue * zoom) + imageCenterOnScreen
                if screenPos > length + 50 { break }

                if screenPos > -50 {

                    // Determine if this line gets a number or is just a small tick mark
                    // (Using a tiny epsilon 0.001 to avoid floating-point math rounding errors)
                    let remainder = abs(currentValue.truncatingRemainder(dividingBy: majorValueStep))
                    let isMajor = remainder < 0.001 || remainder > majorValueStep - 0.001

                    let tickLength: CGFloat = isMajor ? thickness : thickness * 0.4

                    var path = Path()
                    if isHorizontal {
                        path.move(to: CGPoint(x: screenPos, y: thickness - tickLength))
                        path.addLine(to: CGPoint(x: screenPos, y: thickness))
                    } else {
                        path.move(to: CGPoint(x: thickness - tickLength, y: screenPos))
                        path.addLine(to: CGPoint(x: thickness, y: screenPos))
                    }

                    context.stroke(path, with: .color(Color.gray.opacity(0.5)), lineWidth: 1)

                    // ONLY draw the text if it is a major line
                    if isMajor {
                        let text = Text("\(Int(currentValue))")
                            .font(.system(size: 9))
                            .foregroundColor(.gray)
                        let resolvedText = context.resolve(text)

                        if isHorizontal {
                            context.draw(resolvedText, at: CGPoint(x: screenPos + 16, y: thickness - 8))
                        } else {
                            context.translateBy(x: thickness - 8, y: screenPos + 16)
                            context.rotate(by: .degrees(-90))
                            context.draw(resolvedText, at: .zero)
                            context.rotate(by: .degrees(90))
                            context.translateBy(x: -(thickness - 8), y: -(screenPos + 16))
                        }
                    }
                }

                // Increment by the smaller minor step
                currentValue += minorValueStep
            }
        }
        .frame(
            width: axis == .vertical ? 24 : nil,
            height: axis == .horizontal ? 24 : nil
        )
        .background(Color(NSColor.windowBackgroundColor))
    }
}
