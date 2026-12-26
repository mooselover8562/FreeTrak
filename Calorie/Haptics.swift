//
//  Haptics.swift
//  Calorie
//
//  Touch feedback, weighted by what a button does. iOS plays none of it when System Haptics is off.
//

import UIKit

@MainActor
enum Haptics {
    // Lightest to heaviest.

    /// A choice, switch, stepper or page moved.
    static func tick() { UISelectionFeedbackGenerator().selectionChanged() }
    /// Opening something: header icons, meals, menu items, small side buttons.
    static func light() { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.5) }
    /// A star was turned on or off.
    static func toggled() { UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.7) }
    /// The screen's main button, and the + button.
    static func firm() { UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.75) }
    /// Something was removed.
    static func removed() { UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 0.9) }

    /// Something was saved or added: a double tap that stands apart from the rest.
    static func saved() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}
