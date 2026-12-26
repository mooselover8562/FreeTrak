//
//  CartoonScreen.swift
//  Calorie
//
//  Shared pieces for the screens opened from the front page: backdrop, form cards, buttons and pickers.
//

import SwiftUI

extension ContainerValues {
    /// Content of a `CartoonForm` that sits straight on the backdrop instead of in a card.
    @Entry var isBareRow = false
}

/// A scrolling form on the sunburst. Takes the same `Section` content as `Form` and draws each one as a card.
struct CartoonForm<Content: View>: View {
    /// Small lettering in the bar.
    let subtitle: String
    /// Big outlined lettering at the top. Leave out when the content has its own.
    var title: String?
    var onClose: (() -> Void)?
    /// Set on steps in a flow, where the corner button goes back instead of closing.
    var closeIsBack = false
    @ViewBuilder var content: Content

    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0

    var body: some View {
        let palette = CartoonTheme(index: themeIndex).palette
        ScrollView {
            VStack(spacing: 20) {
                if let title { CartoonTitle(text: title) }
                Group(sections: content) { sections in
                    ForEach(sections) { section in
                        VStack(alignment: .leading, spacing: 9) {
                            section.header
                                .font(Cartoon.display(22, relativeTo: .title3))
                                .kerning(0.4)
                                .padding(.horizontal, 6)
                                .foregroundStyle(palette.header)
                                .accessibilityAddTraits(.isHeader)
                            if section.content.first?.containerValues.isBareRow == true {
                                section.content
                            } else if !section.content.isEmpty {
                                card(section.content)
                            }
                            section.footer
                                .font(Cartoon.finePrint)
                                .padding(.horizontal, 6)
                                .foregroundStyle(palette.header.opacity(0.9))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 4)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .cartoonScreen(subtitle, palette: palette, closeIsBack: closeIsBack, onClose: onClose)
    }

    private func card(_ rows: SubviewsCollection) -> some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                if row.id != rows.first?.id { DashedLine() }
                row
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    .padding(.vertical, 9)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 3)
        .cartoonCard()
    }
}

extension Cartoon {
    /// Plain rounded type for long passages, which the lettering fonts make hard to read.
    static let finePrint = Font.system(.footnote, design: .rounded, weight: .semibold)
    /// For keys and model names, where letters like I and l must look different.
    static let code = Font.system(.subheadline, design: .monospaced, weight: .medium)
}

extension View {
    /// Backdrop, lettering, colors and bar for a cartoon screen inside a NavigationStack.
    func cartoonScreen(_ subtitle: String, palette: CartoonTheme.Palette, closeIsBack: Bool = false,
                       onClose: (() -> Void)?) -> some View {
        self
            .font(Cartoon.display(18))
            .foregroundStyle(Cartoon.ink)
            .tint(Cartoon.ink)
            .labeledContentStyle(CartoonLabeledContentStyle())
            .buttonStyle(CartoonRowStyle())
            .toggleStyle(CartoonToggleStyle())
            // Cards are always light, even when the sky and status bar are dark.
            .environment(\.colorScheme, .light)
            .background { CartoonBackdrop(palette: palette) }
            .navigationTitle(subtitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(subtitle)
                        .font(Cartoon.script(22, bold: true, relativeTo: .headline))
                        .foregroundStyle(palette.header)
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                }
                if let onClose {
                    ToolbarItem(placement: .cancellationAction) {
                        Button {
                            Haptics.light()
                            onClose()
                        } label: {
                            Image(systemName: closeIsBack ? "chevron.left" : "xmark")
                                .font(.system(size: 19, weight: .black))
                                .foregroundStyle(palette.header)
                                .frame(width: 44, height: 44)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.cartoonPress)
                        .accessibilityLabel(closeIsBack ? "Back" : "Close")
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
            }
    }

    /// Pins the screen's main button to the bottom, above the keyboard.
    func cartoonAction(_ title: String, symbol: String? = nil, isBusy: Bool = false, isDisabled: Bool = false,
                       savesWork: Bool = false, action: @escaping () -> Void) -> some View {
        safeAreaInset(edge: .bottom) {
            CartoonActionButton(title: title, symbol: symbol, isBusy: isBusy, savesWork: savesWork, action: action)
                .disabled(isDisabled || isBusy)
                .padding(.horizontal, 22)
                .padding(.vertical, 10)
        }
    }
}

/// Turning sunburst, a low hill and aged paper.
struct CartoonBackdrop: View {
    let palette: CartoonTheme.Palette

    var body: some View {
        ZStack(alignment: .bottom) {
            Sunburst(palette: palette)
            Hill()
                .fill(palette.ground)
                .stroke(Cartoon.ink, lineWidth: 4)
                .frame(height: 130)
                .padding(.bottom, -10)
            Image("Paper").resizable().opacity(0.9)
            RadialGradient(colors: [.clear, Cartoon.ink.opacity(0.3)], center: .center, startRadius: 280, endRadius: 600)
        }
        .clipped()
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// Big outlined lettering for a screen's name.
struct CartoonTitle: View {
    let text: String
    var height: CGFloat = 72
    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0

    var body: some View {
        InkNumber(text: text, color: CartoonTheme(index: themeIndex).palette.number, outline: 7)
            .frame(height: height)
            .accessibilityElement()
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A big number with a tilted sign under it.
struct CartoonCount: View {
    let text: String
    let caption: String
    let label: String
    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0

    var body: some View {
        VStack(spacing: -6) {
            InkNumber(text: text, color: CartoonTheme(index: themeIndex).palette.number)
                .frame(height: 96)
            Text(caption)
                .font(Cartoon.display(19))
                .kerning(0.8)
                .foregroundStyle(Cartoon.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .background {
                    RoundedRectangle(cornerRadius: 6).fill(Cartoon.cream)
                    RoundedRectangle(cornerRadius: 6).strokeBorder(Cartoon.ink, lineWidth: 3)
                }
                .rotationEffect(.degrees(-2))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

extension CartoonCount {
    init(calories: Int, caption: String = "Calories") {
        self.init(text: calories.formatted(), caption: caption, label: "\(calories.formatted()) calories")
    }
}

struct DashedLine: View {
    var body: some View {
        Path { path in
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: 1000, y: 0))
        }
        .stroke(Cartoon.ink.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        .frame(height: 1.5)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Message shown when there's nothing to list.
struct CartoonNotice: View {
    let symbol: String
    let title: String
    let text: String
    var actionTitle: String?
    var action: () -> Void = {}

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 30, weight: .bold)).accessibilityHidden(true)
            Text(title).font(Cartoon.display(22, relativeTo: .title3)).kerning(0.4)
            Text(text).font(Cartoon.finePrint).multilineTextAlignment(.center)
            if let actionTitle {
                Button(actionTitle, action: action).buttonStyle(CartoonChipStyle()).padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
    }
}

// MARK: - Controls

struct CartoonActionButton: View {
    let title: String
    var symbol: String?
    var isBusy = false
    /// Set when the action plays its own "saved" feedback, so the two don't pile up.
    var savesWork = false
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled
    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0

    var body: some View {
        let palette = CartoonTheme(index: themeIndex).palette
        let isOn = isEnabled || isBusy
        Button {
            if !savesWork { Haptics.firm() }
            action()
        } label: {
            HStack(spacing: 8) {
                if isBusy {
                    ProgressView().tint(palette.buttonIcon)
                } else if let symbol {
                    Image(systemName: symbol).font(.system(size: 17, weight: .black))
                }
                Text(title).font(Cartoon.display(21, relativeTo: .title3)).kerning(0.6)
            }
            .foregroundStyle(isOn ? palette.buttonIcon : Cartoon.ink.opacity(0.55))
            .frame(maxWidth: .infinity, minHeight: 54)
            .cartoonCard(fill: isOn ? palette.button : Color(hex: 0xD8C9A8), radius: 27)
            .contentShape(.capsule)
        }
        .buttonStyle(.cartoonPress)
    }
}

/// A form row that's a button. Fills the card's width, with a chevron when it leads somewhere.
struct CartoonRowStyle: ButtonStyle {
    var showsChevron = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.label.foregroundStyle(configuration.role == .destructive ? Cartoon.red : Cartoon.ink)
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .black)).accessibilityHidden(true)
            }
        }
        .frame(minHeight: 32)
        .contentShape(.rect)
        .opacity(isEnabled ? (configuration.isPressed ? 0.55 : 1) : 0.4)
        .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Small outlined pill, filled when it's the current choice.
struct CartoonChipStyle: ButtonStyle {
    var isSelected = false
    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0

    func makeBody(configuration: Configuration) -> some View {
        CartoonPressStyle().makeBody(configuration: configuration)
            .font(Cartoon.display(17))
            .foregroundStyle(Cartoon.ink)
            .padding(.horizontal, 14)
            .frame(minWidth: 48, minHeight: 36)
            .background {
                Capsule().fill(isSelected ? CartoonTheme(index: themeIndex).palette.tab : Cartoon.white)
                Capsule().strokeBorder(Cartoon.ink, lineWidth: 2.5)
            }
            .contentShape(.capsule)
    }
}

/// Round outlined icon used in lists and on steppers.
struct CartoonBadge: View {
    let symbol: String
    var fill = Cartoon.white
    var tint = Cartoon.ink
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .black))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background {
                Circle().fill(fill)
                Circle().strokeBorder(Cartoon.ink, lineWidth: 2.5)
            }
            .contentShape(.circle)
    }
}

/// Outlined switch that fills with the day's color.
struct CartoonToggleStyle: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0

    func makeBody(configuration: Configuration) -> some View {
        Button {
            Haptics.tick()
            withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.3)) { configuration.isOn.toggle() }
        } label: {
            HStack {
                configuration.label
                Spacer(minLength: 8)
                Capsule()
                    .fill(configuration.isOn ? CartoonTheme(index: themeIndex).palette.tab : Color(hex: 0xD8C9A8))
                    .strokeBorder(Cartoon.ink, lineWidth: 2.5)
                    .frame(width: 58, height: 34)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(Cartoon.white).strokeBorder(Cartoon.ink, lineWidth: 2.5).frame(width: 34, height: 34)
                    }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch) }
    }
}

struct CartoonLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.label
            Spacer(minLength: 0)
            configuration.content.multilineTextAlignment(.trailing)
        }
    }
}

/// Outlined segmented choice.
struct SegmentedPicker<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [(value: Value, label: String)]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0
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
                        .font(Cartoon.display(17))
                        .kerning(0.3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(Cartoon.ink)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(CartoonTheme(index: themeIndex).palette.tab)
                                    .matchedGeometryEffect(id: "choice", in: highlight)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.cartoonPress)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background {
            Capsule().fill(Cartoon.cream)
            Capsule().strokeBorder(Cartoon.ink, lineWidth: 2.5)
        }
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
                    Text(label(selection)).font(Cartoon.script(17)).multilineTextAlignment(.trailing)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 12, weight: .black))
                }
                .frame(minHeight: 32)
            }
            .menuStyle(.button)
            .buttonStyle(.cartoonPress)
        }
    }
}

/// Rounded search box.
struct CartoonSearchField: View {
    let prompt: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .black)).accessibilityHidden(true)
            TextField(prompt, text: $text)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 32, height: 44)
                }
                .buttonStyle(.cartoonPress)
                .accessibilityLabel("Clear")
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 50)
        .cartoonCard(fill: Cartoon.white, radius: 25)
    }
}

// MARK: - Add menu

/// The ways to add food, in a card that pops out of the + button. Tap anywhere else to close it.
struct AddFoodMenu: View {
    let palette: CartoonTheme.Palette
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
                if index > 0 { DashedLine() }
                Button {
                    Haptics.light()
                    onPick(item.action)
                } label: {
                    HStack(spacing: 11) {
                        CartoonBadge(symbol: item.symbol, fill: [palette.tab, palette.ground, palette.rays][index % 3], size: 34)
                            .accessibilityHidden(true)
                        Text(item.title)
                            .font(Cartoon.display(18))
                            .kerning(0.3)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .padding(.vertical, 6)
                }
                .buttonStyle(CartoonRowStyle())
                .disabled(item.action == .camera && !CameraPicker.isAvailable)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 4)
        .frame(width: 258)
        .cartoonCard(radius: 20)
        .foregroundStyle(Cartoon.ink)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, onClose)
    }
}
