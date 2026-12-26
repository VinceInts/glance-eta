// Reads the text in a screenshot and fails if it doesn't match a pattern.
// Usage: swift expect-text.swift <image> <regex>
import Foundation
import Vision

let args = CommandLine.arguments
let request = VNRecognizeTextRequest()
try VNImageRequestHandler(url: URL(fileURLWithPath: args[1])).perform([request])
let text = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " | ")
let name = URL(fileURLWithPath: args[1]).lastPathComponent

if text.range(of: args[2], options: .regularExpression) != nil {
    print("::notice title=\(name)::\(text)")
} else {
    print("::error title=\(name)::Expected /\(args[2])/ but read: \(text)")
    exit(1)
}
