import XCTest
@testable import RibbonKit

final class SheetSortTests: XCTestCase {
    func testLeadingNumber() {
        XCTAssertEqual(SheetSort.leadingNumber("12800"), 12800)
        XCTAssertEqual(SheetSort.leadingNumber("12,800"), 12800)
        XCTAssertEqual(SheetSort.leadingNumber("1.79"), 1.79)
        XCTAssertEqual(SheetSort.leadingNumber(".5"), 0.5)
        XCTAssertEqual(SheetSort.leadingNumber("3/8"), 0.375)
        XCTAssertEqual(SheetSort.leadingNumber("1/4-20"), 0.25)
        XCTAssertEqual(SheetSort.leadingNumber("1 1/4"), 1.25)
        XCTAssertEqual(SheetSort.leadingNumber("1-1/4-7"), 1.25)
        XCTAssertEqual(SheetSort.leadingNumber("#10-24"), 10)
        XCTAssertEqual(SheetSort.leadingNumber("10-24"), 10)
        XCTAssertEqual(SheetSort.leadingNumber("-40"), -40)
        XCTAssertNil(SheetSort.leadingNumber("—"))
        XCTAssertNil(SheetSort.leadingNumber("Grade 5"))
    }

    func testNumberColumnDescendingPutsLargestFirst() {
        let cells = ["9400", "12800", "1.5", "—", "16300"]
        XCTAssertEqual(SheetSort.order(cells, ascending: false), [4, 1, 0, 2, 3])
    }

    func testBlanksStayAtBottomAscending() {
        let cells = ["9400", "—", "12800", "", "1.5"]
        XCTAssertEqual(SheetSort.order(cells, ascending: true), [4, 0, 2, 1, 3])
    }

    func testFractionsSortByValue() {
        let cells = ["1/2", "3/8", "1 1/4", "#10-24", "1/4-20"]
        XCTAssertEqual(SheetSort.order(cells, ascending: true), [4, 1, 0, 2, 3])
    }

    func testTextColumnIsNaturalAToZ() {
        let cells = ["Grade 10", "grade 5", "Alloy", "Zinc"]
        XCTAssertTrue(SheetSort.isTextColumn(cells))
        XCTAssertEqual(SheetSort.order(cells, ascending: true), [2, 1, 0, 3])
        XCTAssertEqual(SheetSort.order(cells, ascending: false), [3, 0, 1, 2])
    }

    func testCallerSortValuesRankWords() {
        // No / Some / Yes / Very ranked 0...3, one row with no value.
        let ranks: [Double?] = [0, 3, nil, 1, 2]
        XCTAssertEqual(SheetSort.order(numbers: ranks, ascending: false), [1, 4, 3, 0, 2])
        XCTAssertEqual(SheetSort.order(numbers: ranks, ascending: true), [0, 3, 4, 1, 2])
    }

    func testTiesKeepOriginalOrder() {
        let cells = ["20", "10", "20", "10"]
        XCTAssertEqual(SheetSort.order(cells, ascending: false), [0, 2, 1, 3])
    }
}
