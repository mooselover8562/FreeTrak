//
//  CartoonThemeTests.swift
//  CalorieTests
//

import Foundation
import Testing
@testable import Calorie

struct CartoonThemeTests {
    @Test func widgetShowsEveryPictureInFiveHours() {
        let start = Date(timeIntervalSinceReferenceDate: 820_000_800)
        let shown = (0..<5).map { CartoonTheme.forHour(of: start + Double($0) * 3600) }
        #expect(Set(shown).count == CartoonTheme.allCases.count)
    }

    @Test(arguments: CartoonTheme.allCases)
    func widgetLinkOpensTheSamePicture(theme: CartoonTheme) {
        #expect(CartoonTheme(url: theme.url) == theme)
    }

    @Test(arguments: ["freetrak://theme/9", "freetrak://theme/x", "freetrak://other/1", "https://theme/1"])
    func ignoresOtherLinks(link: String) throws {
        #expect(CartoonTheme(url: try #require(URL(string: link))) == nil)
    }
}
