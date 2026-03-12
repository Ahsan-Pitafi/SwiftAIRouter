import XCTest
@testable import SwiftAIRouter

final class FailureClassifierTests: XCTestCase {
    func testNetworkFailureIsRetryableAndFallbackEligible() {
        let classification = FailureClassifier().classify(AIRouterError.networkFailure("timeout"))
        XCTAssertTrue(classification.isRetryable)
        XCTAssertTrue(classification.shouldFallback)
    }

    func testBadRequestIsNotRetryable() {
        let classification = FailureClassifier().classify(
            AIRouterError.providerRejectedRequest(statusCode: 400, message: "bad request")
        )

        XCTAssertFalse(classification.isRetryable)
        XCTAssertTrue(classification.shouldFallback)
    }

    func testEncodingFailureIsTerminal() {
        let classification = FailureClassifier().classify(
            AIRouterError.requestEncodingFailed("invalid payload")
        )

        XCTAssertFalse(classification.isRetryable)
        XCTAssertFalse(classification.shouldFallback)
    }
}
