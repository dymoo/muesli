import FoundationModels
import XCTest

@testable import Muesli

final class IntelligenceTests: XCTestCase {
  func testLocalSummary() async throws {
    guard SystemLanguageModel.default.isAvailable else {
      throw XCTSkip("Apple Intelligence unavailable")
    }
    let summary = try await Intelligence.summarize(
      "Project Cobalt review. 00:01:04 Maya: The team approved the design. I will deliver the Cobalt prototype on Friday. 00:01:11 Sam: We still need the shipping address."
    )
    XCTAssertTrue(summary.localizedCaseInsensitiveContains("Friday"))
    XCTAssertTrue(summary.localizedCaseInsensitiveContains("Cobalt"))
  }
}
