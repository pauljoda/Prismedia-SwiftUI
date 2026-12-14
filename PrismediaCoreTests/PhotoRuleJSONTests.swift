import XCTest

@testable import PrismediaCore

final class PhotoRuleJSONTests: XCTestCase {
    func testRulesOfOtherMediaAndGroupsSurviveSavingWithTheTypeFirst() throws {
        let json = """
            {"type":"group","operator":"or","children":[\
            {"type":"condition","entityTypes":["video"],"field":"duration","operator":"greater_than","value":600},\
            {"type":"group","operator":"and","children":[\
            {"type":"condition","entityTypes":["image"],"field":"tags","operator":"in","value":["sea","lake"]},\
            {"type":"condition","entityTypes":["image"],"field":"rating","operator":"is_null","value":null}]}]}
            """
        let rules = try JSONDecoder().decode(PhotoRuleGroup.self, from: Data(json.utf8))

        XCTAssertEqual(try PhotoRuleJSON.text(rules), json)
        guard case .condition(let other) = rules.rules[0] else { return XCTFail("The first rule is no condition") }
        XCTAssertNil(other.field)
    }
}
