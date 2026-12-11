@testable import penteLive
import UIKit
import XCTest

final class PenteColorsTests: XCTestCase {
    private let dark = UITraitCollection(userInterfaceStyle: .dark)
    private let light = UITraitCollection(userInterfaceStyle: .light)

    func testContrastBlackWhite() {
        XCTAssertEqual(PenteColors.contrastRatio(.black, .white), 21, accuracy: 0.01)
    }

    func testDarkNameBecomesReadableOnBlackKeepingHue() {
        let darkGreen = UIColor(red: 0, green: 0x40 / 255.0, blue: 0, alpha: 1)
        let resolved = PenteColors.readableNameColor(darkGreen).resolvedColor(with: dark)
        XCTAssertGreaterThanOrEqual(PenteColors.contrastRatio(resolved, .black), 4.5)
        var h1: CGFloat = 0, h2: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        darkGreen.getHue(&h1, saturation: &s, brightness: &b, alpha: &a)
        resolved.getHue(&h2, saturation: &s, brightness: &b, alpha: &a)
        XCTAssertEqual(h1, h2, accuracy: 0.01)
    }

    func testPaleNameBecomesReadableOnWhite() {
        let yellow = UIColor(red: 1, green: 1, blue: 0, alpha: 1)
        let resolved = PenteColors.readableNameColor(yellow).resolvedColor(with: light)
        XCTAssertGreaterThanOrEqual(PenteColors.contrastRatio(resolved, .white), 4.5)
    }

    func testReadableColourIsUnchanged() {
        let red = UIColor(red: 0.8, green: 0, blue: 0, alpha: 1)
        XCTAssertEqual(PenteColors.readableNameColor(red).resolvedColor(with: light), red)
    }

    func testRowHighlightHasDarkVariant() {
        XCTAssertGreaterThan(PenteColors.relativeLuminance(PenteColors.rowHighlight.resolvedColor(with: light)), 0.7)
        XCTAssertLessThan(PenteColors.relativeLuminance(PenteColors.rowHighlight.resolvedColor(with: dark)), 0.1)
        XCTAssertLessThan(PenteColors.relativeLuminance(PenteColors.beginnerHighlight.resolvedColor(with: dark)), 0.1)
    }

    func testActionColoursReadableOnBothBackgrounds() {
        for colour in [PenteColors.acceptGreen, PenteColors.declineRed] {
            XCTAssertGreaterThanOrEqual(PenteColors.contrastRatio(colour.resolvedColor(with: dark), .black), 4.5)
            XCTAssertGreaterThanOrEqual(PenteColors.contrastRatio(colour.resolvedColor(with: light), .white), 4.5)
        }
    }

    func testActionBlueReadableOnBothBackgrounds() {
        XCTAssertGreaterThanOrEqual(PenteColors.contrastRatio(PenteColors.actionBlue.resolvedColor(with: dark), .black), 4.5)
        XCTAssertEqual(PenteColors.actionBlue.resolvedColor(with: light), UIColor.blue)
    }
}
