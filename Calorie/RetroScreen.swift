//
//  RetroScreen.swift
//  Calorie
//
//  Shared pieces for the screens opened from the front page: form cards, buttons and pickers.
//

import SwiftUI

extension ContainerValues {
    /// Content of a `RetroForm` that sits straight on the background instead of in a card.
    @Entry var isBareRow = false
}

/// A scrolling form. Takes the same `Section` content as `Form` and draws each one as a card.
struct RetroForm<Content: View>: View {
    /// Name in the bar.
    let subtitle: String
    /// Big title at the top. Leave out when the content has its own.
    var title: String?
    var onClose: (() -> Void)?
    /// Set on steps in a flow, where the corner button goes back instead of closing.
    var closeIsBack = false
    @ViewBuilder var content: Content


    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let title { RetroTitle(text: title) }
                Group(sections: content) { sections in
                    ForEach(sections) { section in
                        VStack(alignment: .leading, spacing: 9) {
                            section.header
                                .font(Retro.display(17, relativeTo: .headline))
                                .padding(.horizontal, 4)
                                .foregroundStyle(Retro.print)
                                .accessibilityAddTraits(.isHeader)
                            if section.content.first?.containerValues.isBareRow == true {
                                section.content
                            } else if !section.content.isEmpty {
                                card(section.content)
                            }
                            section.footer
                                .font(Retro.finePrint)
                                .padding(.horizontal, 4)
                                .foregroundStyle(Retro.print)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, Retro.margin)
            .padding(.top, 4)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .retroScreen(subtitle, closeIsBack: closeIsBack, onClose: onClose)
    }

    private func card(_ rows: SubviewsCollection) -> some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                if row.id != rows.first?.id { RowDivider() }
                row
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    .padding(.vertical, 9)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 3)
        .retroCard()
    }
}

extension View {
    /// Background, lettering, colors and bar for a screen inside a NavigationStack.
    func retroScreen(_ subtitle: String, closeIsBack: Bool = false,
                       onClose: (() -> Void)?) -> some View {
        self
            .font(Retro.display(17))
            .foregroundStyle(Retro.ink)
            .tint(Retro.ink)
            .labeledContentStyle(RetroLabeledContentStyle())
            .buttonStyle(RetroRowStyle())
            .toggleStyle(RetroToggleStyle())
            .background { Retro.body.ignoresSafeArea() }
            .navigationTitle(subtitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(subtitle)
                        .font(Retro.display(18, relativeTo: .headline))
                        .foregroundStyle(Retro.print)
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                }
                if let onClose {
                    ToolbarItem(placement: .cancellationAction) {
                        Button {
                            Haptics.light()
                            onClose()
                        } label: {
                            Image(systemName: closeIsBack ? "chevron.left" : "xmark")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Retro.ink)
                                .frame(width: 40, height: 40)
                                .retroCard(radius: 20)
                                .frame(width: 44, height: 44)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.retroPress)
                        .accessibilityLabel(closeIsBack ? "Back" : "Close")
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
            }
    }

    /// Pins the screen's main button to the bottom, above the keyboard.
    func retroAction(_ title: String, symbol: String? = nil, isBusy: Bool = false, isDisabled: Bool = false,
                       savesWork: Bool = false, action: @escaping () -> Void) -> some View {
        safeAreaInset(edge: .bottom) {
            RetroActionButton(title: title, symbol: symbol, isBusy: isBusy, savesWork: savesWork, action: action)
                .disabled(isDisabled || isBusy)
                .padding(.horizontal, Retro.margin)
                .padding(.vertical, 10)
        }
    }
}

/// Big lettering for a screen's name.
struct RetroTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Retro.display(34, relativeTo: .largeTitle))
            .foregroundStyle(Retro.print)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A panel with a big number under its label.
struct RetroCount: View {
    let text: String
    var unit: String?
    let caption: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(caption).font(Retro.display(14, relativeTo: .subheadline))
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(text)
                    .font(.custom("Futura-Medium", fixedSize: 64))
                    .tracking(-1.5)
                    .foregroundStyle(Retro.number)
                    .contentTransition(.numericText())
                if let unit { Text(unit).font(Retro.display(20)).foregroundStyle(Retro.dim) }
            }
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: 68)
                .padding(.leading, -3)
        }
        .animation(.snappy(duration: 0.25), value: text)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 10)
        .retroCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

extension RetroCount {
    init(calories: Int, caption: String = "Calories") {
        self.init(text: calories.formatted(), caption: caption, label: "\(calories.formatted()) calories")
    }
}

struct RowDivider: View {
    var body: some View {
        Retro.soft.frame(height: 1).accessibilityHidden(true)
    }
}

/// Message shown when there's nothing to list.
struct RetroNotice: View {
    let symbol: String
    let title: String
    let text: String
    var actionTitle: String?
    var action: () -> Void = {}

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 30, weight: .bold)).accessibilityHidden(true)
            Text(title).font(Retro.display(20, relativeTo: .title3))
            Text(text).font(Retro.finePrint).multilineTextAlignment(.center)
            if let actionTitle {
                Button(actionTitle, action: action).buttonStyle(RetroChipStyle()).padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
    }
}

// MARK: - Controls

struct RetroActionButton: View {
    let title: String
    var symbol: String?
    var isBusy = false
    /// Set when the action plays its own "saved" feedback, so the two don't pile up.
    var savesWork = false
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let isOn = isEnabled || isBusy
        Button {
            if !savesWork { Haptics.firm() }
            action()
        } label: {
            HStack(spacing: 8) {
                if isBusy {
                    ProgressView().tint(Retro.white)
                } else if let symbol {
                    Image(systemName: symbol).font(.system(size: 17, weight: .bold))
                }
                Text(title).font(Retro.display(19, relativeTo: .title3))
            }
            .foregroundStyle(isOn ? Retro.white : Retro.dim)
            .frame(maxWidth: .infinity, minHeight: 54)
            .retroCard(fill: isOn ? Retro.red : Retro.soft, radius: 16)
            .contentShape(.rect)
        }
        .buttonStyle(.retroPress)
    }
}

/// A form row that's a button. Fills the card's width, with a chevron when it leads somewhere.
struct RetroRowStyle: ButtonStyle {
    var showsChevron = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.label.foregroundStyle(configuration.role == .destructive ? Retro.alert : Retro.ink)
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).accessibilityHidden(true)
            }
        }
        .frame(minHeight: 32)
        .contentShape(.rect)
        .opacity(isEnabled ? (configuration.isPressed ? 0.55 : 1) : 0.4)
        .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Small pill, red when it's the current choice.
struct RetroChipStyle: ButtonStyle {
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        RetroPressStyle().makeBody(configuration: configuration)
            .font(Retro.display(16))
            .foregroundStyle(isSelected ? Retro.white : Retro.ink)
            .padding(.horizontal, 14)
            .frame(minWidth: 48, minHeight: 36)
            .background { Capsule().fill(isSelected ? Retro.red : Retro.soft) }
            .contentShape(.capsule)
    }
}

/// Round icon used in lists and on steppers.
struct RetroBadge: View {
    let symbol: String
    var fill = Retro.soft
    var tint = Retro.ink
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.38, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background { Circle().fill(fill) }
            .contentShape(.circle)
    }
}

/// Flat switch that turns red.
struct RetroToggleStyle: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        Button {
            Haptics.tick()
            withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.3)) { configuration.isOn.toggle() }
        } label: {
            HStack {
                configuration.label
                Spacer(minLength: 8)
                Capsule()
                    .fill(configuration.isOn ? Retro.red : Retro.soft)
                    .frame(width: 56, height: 32)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(Retro.white).padding(4)
                    }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch) }
    }
}

struct RetroLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.label
            Spacer(minLength: 0)
            configuration.content.multilineTextAlignment(.trailing)
        }
    }
}

/// Segmented choice, with a red key that slides to the current one.
struct SegmentedPicker<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [(value: Value, label: String)]
    /// Set when it sits inside a panel, so its own background shows.
    var onPanel = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var highlight

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let isSelected = option.value == selection
                Button {
                    if !isSelected { Haptics.tick() }
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.2)) { selection = option.value }
                } label: {
                    Text(option.label)
                        .font(Retro.display(16))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(isSelected ? Retro.white : Retro.ink)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Retro.red)
                                    .matchedGeometryEffect(id: "choice", in: highlight)
                            }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.retroPress)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .retroCard(fill: onPanel ? Retro.soft.opacity(0.55) : Retro.panel, radius: 14)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// A row that picks one value from a menu.
struct MenuPickerRow<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [Value]
    let label: (Value) -> String

    var body: some View {
        LabeledContent(title) {
            Menu {
                Picker(title, selection: $selection) {
                    ForEach(options, id: \.self) { Text(label($0)).tag($0) }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(label(selection)).font(Retro.display(15)).multilineTextAlignment(.trailing)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 12, weight: .bold))
                }
                .frame(minHeight: 32)
            }
            .menuStyle(.button)
            .buttonStyle(.retroPress)
        }
    }
}

/// Rounded search box.
struct RetroSearchField: View {
    let prompt: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .bold)).accessibilityHidden(true)
            TextField(prompt, text: $text)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 32, height: 44)
                }
                .buttonStyle(.retroPress)
                .accessibilityLabel("Clear")
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 50)
        .retroCard(radius: 16)
    }
}

// MARK: - Add menu

/// The ways to add food, in a card that pops out of the + button. Tap anywhere else to close it.
struct AddFoodMenu: View {
    let onPick: (AddAction) -> Void
    let onClose: () -> Void

    private static let items: [(action: AddAction, title: String, symbol: String)] = [
        (.recents, "Recents and favorites", "clock.arrow.circlepath"),
        (.search, "Search foods", "magnifyingglass"),
        (.quickAdd, "Quick add calories", "bolt.fill"),
        (.scan, "Scan a barcode", "barcode"),
        (.describe, "Describe a meal", "text.bubble.fill"),
        (.library, "Choose a photo", "photo.fill"),
        (.camera, "Take a photo", "camera.fill"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(Self.items.enumerated()), id: \.offset) { index, item in
                if index > 0 { RowDivider() }
                Button {
                    Haptics.light()
                    onPick(item.action)
                } label: {
                    HStack(spacing: 11) {
                        RetroBadge(symbol: item.symbol, size: 34)
                            .accessibilityHidden(true)
                        Text(item.title)
                            .font(Retro.display(17))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .padding(.vertical, 6)
                }
                .buttonStyle(RetroRowStyle())
                .disabled(item.action == .camera && !CameraPicker.isAvailable)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 4)
        .frame(width: 258)
        .retroCard()
        .foregroundStyle(Retro.ink)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, onClose)
    }
}
