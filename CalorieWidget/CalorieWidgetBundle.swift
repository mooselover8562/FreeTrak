//
//  CalorieWidgetBundle.swift
//  CalorieWidget
//
//  Created by Luca Petroni on 11/23/26.
//

import WidgetKit
import SwiftUI

@main
struct CalorieWidgetBundle: WidgetBundle {
    init() { Cartoon.registerFonts() }

    var body: some Widget {
        CalorieWidget()
        LockRingsWidget()
        LockCaloriesWidget()
        LockSummaryWidget()
    }
}
