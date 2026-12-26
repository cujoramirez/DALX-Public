//
//  TrackpadScrollHandler.swift
//  DALX
//

import SwiftUI
import AppKit

struct TrackpadScrollHandler: NSViewRepresentable {
    var isHovering: Bool
    var onScroll: (CGSize) -> Void

    func makeNSView(context: Context) -> ScrollCatcher {
        let view = ScrollCatcher()
        view.onScroll = onScroll
        view.isHovering = isHovering
        return view
    }

    func updateNSView(_ nsView: ScrollCatcher, context: Context) {
        nsView.isHovering = isHovering
        nsView.onScroll = onScroll
    }

    class ScrollCatcher: NSView {
        var isHovering: Bool = false
        var onScroll: ((CGSize) -> Void)?
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()

            // Register the scroll monitor only once when the view appears
            if window != nil && monitor == nil {
                monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                    // Instantly ignore the scroll if SwiftUI says the mouse isn't over the canvas
                    guard let self = self, self.isHovering else { return event }

                    let dx = event.hasPreciseScrollingDeltas ? event.scrollingDeltaX : event.deltaX * 5
                    let dy = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.deltaY * 5

                    if dx != 0 || dy != 0 {
                        DispatchQueue.main.async {
                            self.onScroll?(CGSize(width: dx, height: dy))
                        }
                    }

                    // Consume the event (returns nil) so it doesn't accidentally scroll other sidebars
                    return nil
                }
            }
        }

        // Clean up the memory listener if the canvas is closed
        deinit {
            if let monitor = monitor {
                NSEvent.removeMonitor(monitor)
            }
        }
    }
}
