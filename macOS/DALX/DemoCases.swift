import AppKit

/// Six results from demo.py share the same mathematical source geometry.
/// The pixel buffer is created locally. No study files or network requests.
@MainActor
enum DemoCases {
    static let catalog = [
        ("baseline", "01  Baseline", "360 px / 900 px = 0.4. With 0.3 mm per pixel, the widths are 108 mm and 270 mm."),
        ("no-spacing", "02  No spacing", "Both widths lose their millimetre scale. Their ratio still uses the original pixels."),
        ("no-ribs", "03  Missing ribs", "The inner rib margin is missing. Lung width cannot replace it."),
        ("ap", "04  AP view", "The projection changes to AP. The ratio requires a PA view."),
        ("rotation", "05  Rotation flag", "A simulated quality flag blocks rotation-sensitive measurements."),
        ("abstain", "06  Abstain", "The entire run is withheld. Every record still carries a reason.")
    ]

    static func ellipse(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> [[Double]] {
        (0..<64).map { i in
            let t = Double(i) * Double.pi / 32
            return [x + rx * cos(t), y + ry * sin(t)]
        }
    }

    // Generate an implicit VR little-endian DICOM image dataset without a file header.
    static func dataset() -> Data {
        var data = Data()
        func word(_ value: Int) -> [UInt8] { [UInt8(value & 255), UInt8((value >> 8) & 255)] }
        func field(_ tag: Int, _ bytes: [UInt8], group: Int = 0x28) {
            data.append(contentsOf: word(group) + word(tag))
            data.append(contentsOf: word(bytes.count) + word(bytes.count >> 16))
            data.append(contentsOf: bytes)
        }
        field(2, word(1))
        field(4, Array("MONOCHROME2 ".utf8))
        field(0x10, word(2000))
        field(0x11, word(1600))
        field(0x100, word(8))
        field(0x101, word(8))
        field(0x102, word(7))
        field(0x103, word(0))
        var pixels = [UInt8](repeating: 20, count: 1600 * 2000)
        for y in stride(from: 0, to: 2000, by: 100) {
            for x in 0..<1600 { pixels[y * 1600 + x] = 33 }
        }
        for x in stride(from: 0, to: 1600, by: 100) {
            for y in 0..<2000 { pixels[y * 1600 + x] = 33 }
        }
        for (cx, cy, rx, ry) in [(380,980,240,690), (1140,995,220,670), (800,1230,180,340)] {
            for y in (cy-ry)...(cy+ry) {
                let dy = Double(y-cy) / Double(ry)
                let dx = Int(Double(rx) * sqrt(max(0,1-dy*dy)))
                for x in (cx-dx)...(cx+dx) {
                    let u = Double(x-cx)/Double(rx)
                    pixels[y*1600+x] = UInt8(82 + 64 * max(0,1-u*u-dy*dy))
                }
            }
        }
        field(0x10, pixels, group: 0x7fe0)
        return data
    }

    static func make() throws -> [(MedicalImage, Data)] {
        guard let file = Bundle.main.url(forResource: "Examples", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let results = try JSONDecoder().decode([String:[Measurement]].self, from: Data(contentsOf: file))
        let image = try DICOMImageRenderer().render(DICOMParser(data: dataset()).parse())
        let contours = ["lung_right": ellipse(380,980,240,690),
                        "lung_left": ellipse(1140,995,220,670), "heart": ellipse(800,1230,180,340)]
        return try catalog.map { key, title, _ in
            guard let rows = results[key], rows.count == 12 else { throw CocoaError(.fileReadCorruptFile) }
            let measurementJSON = try JSONSerialization.jsonObject(with: JSONEncoder().encode(rows))
            let payload: [String:Any] = [
                "contours": key == "abstain" ? [:] : contours,
                "measurements": measurementJSON,
                "qc": ["view": key == "ap" ? "AP" : "PA",
                       "scale_mode": key == "no-spacing" ? "ratio_only" : "absolute"]
            ]
            var example = MedicalImage(url: file.deletingLastPathComponent().appendingPathComponent(key),
                                       image: image, viewLabel: "Synthetic")
            example.name = title
            return (example, try JSONSerialization.data(withJSONObject: payload))
        }
    }
}
