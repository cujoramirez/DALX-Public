// A standalone client for demo.py --json. Synthetic examples only.
import Foundation

struct Measurement: Decodable {
    let name: String
    let status: String
    let reasonCode: String
    let value: Double?

    var consistent: Bool {
        if status == "ok" {
            return reasonCode == "OK" && value?.isFinite == true
        }
        return value == nil && !reasonCode.isEmpty && reasonCode != "OK"
    }
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let decoder = JSONDecoder()
decoder.keyDecodingStrategy = .convertFromSnakeCase
let data = FileHandle.standardInput.readDataToEndOfFile()
guard let cases = try? decoder.decode([String: [Measurement]].self, from: data),
      !cases.isEmpty else { fail("Expected JSON from demo.py --json") }

for name in cases.keys.sorted() {
    guard let rows = cases[name], rows.count == 12,
          Set(rows.map(\.name)).count == 12, rows.allSatisfy(\.consistent),
          let ratio = rows.first(where: { $0.name == "cardiothoracic_ratio" })
    else { fail("Incomplete or inconsistent measurements in \(name)") }
    if let value = ratio.value {
        print("\(name): ratio \(value)")
    } else {
        print("\(name): withheld (\(ratio.reasonCode))")
    }
}
