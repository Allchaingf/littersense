//
//  Components.swift
//  LitterSense
//
//  Reusable UI component library + UIKit bridges.
//  Everything here is iOS 14 compatible (no .background{}/.overlay{}
//  trailing-closure builders, no Material/Gauge/Canvas, no PHPicker iOS15 API).
//

import SwiftUI
import UIKit
import PhotosUI

// MARK: - Buttons

enum AppButtonKind {
    case primary, signal, tertiary, secondary, ghost, danger

    var bg: Color {
        switch self {
        case .primary: return AppColor.primary
        case .signal: return AppColor.signal
        case .tertiary: return AppColor.tertiary
        case .secondary: return AppColor.secondary
        case .ghost: return AppColor.card
        case .danger: return AppColor.error
        }
    }
    var fg: Color {
        switch self {
        case .primary: return AppColor.onPrimary
        case .signal: return AppColor.onSignal
        case .tertiary: return Color.white
        case .secondary: return AppColor.onSecondary
        case .ghost: return AppColor.primary
        case .danger: return Color.white
        }
    }
}

struct AppButton: View {
    let title: String
    var icon: String? = nil
    var kind: AppButtonKind = .primary
    var fill: Bool = true
    let action: () -> Void

    @State private var pressed = false

    var body: some View {
        Button(action: {
            Haptics.tap()
            action()
        }) {
            HStack(spacing: 9) {
                if let icon = icon {
                    Image(systemName: icon).font(.system(size: 15, weight: .bold))
                }
                Text(title).font(.system(size: 16, weight: .bold, design: .rounded))
            }
            .foregroundColor(kind.fg)
            .frame(maxWidth: fill ? .infinity : nil)
            .padding(.vertical, 14)
            .padding(.horizontal, fill ? 8 : 22)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(kind.bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(kind == .ghost ? AppColor.border : Color.clear, lineWidth: 1.2)
            )
            .shadow(color: kind.bg.opacity(kind == .ghost ? 0 : 0.30), radius: 10, x: 0, y: 5)
            .scaleEffect(pressed ? 0.96 : 1)
        }
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { pressed = true } }
                .onEnded { _ in withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { pressed = false } }
        )
    }
}

// MARK: - Card

struct Card<Content: View>: View {
    var padding: CGFloat = 16
    let content: Content
    init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }
    var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(AppColor.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(AppColor.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.18), radius: 12, x: 0, y: 6)
    }
}

// MARK: - Section header

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var icon: String? = nil
    var accent: Color = AppColor.primary

    var body: some View {
        HStack(spacing: 12) {
            if let icon = icon {
                IconBadge(icon: icon, color: accent)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppFont.sectionTitle)
                    .foregroundColor(AppColor.textHeading)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(AppFont.caption)
                        .foregroundColor(AppColor.textSecondary)
                }
            }
            Spacer()
        }
    }
}

struct IconBadge: View {
    let icon: String
    var color: Color = AppColor.primary
    var size: CGFloat = 38
    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.45, weight: .bold))
            .foregroundColor(color)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
                    .fill(color.opacity(0.18))
            )
    }
}

// MARK: - Inputs

struct AppTextField: View {
    let title: String
    @Binding var text: String
    var placeholder: String = ""
    var icon: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            FieldLabel(title)
            HStack(spacing: 9) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppColor.textSecondary)
                }
                TextField(placeholder, text: $text)
                    .font(AppFont.value)
                    .foregroundColor(AppColor.textBody)
            }
            .fieldBox()
        }
    }
}

struct NumberField: View {
    let title: String
    @Binding var value: Double
    var suffix: String = ""
    var icon: String? = nil

    @State private var text: String = ""
    @State private var editing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            FieldLabel(title)
            HStack(spacing: 9) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppColor.textSecondary)
                }
                TextField("0", text: $text, onEditingChanged: { e in
                    editing = e
                    if !e { commit() }
                })
                .keyboardType(.decimalPad)
                .font(AppFont.value)
                .foregroundColor(AppColor.textBody)
                if !suffix.isEmpty {
                    Text(suffix)
                        .font(AppFont.caption)
                        .foregroundColor(AppColor.textSecondary)
                }
            }
            .fieldBox()
        }
        .onAppear { text = Self.format(value) }
        .onChange(of: value) { nv in if !editing { text = Self.format(nv) } }
        .onChange(of: text) { _ in if editing { commit() } }
    }

    private func commit() {
        let cleaned = text.replacingOccurrences(of: ",", with: ".")
        if let d = Double(cleaned) { value = d }
        else if cleaned.isEmpty { value = 0 }
    }

    static func format(_ v: Double) -> String {
        if v == v.rounded() { return String(Int(v)) }
        return String(format: "%.2f", v)
    }
}

struct FieldLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundColor(AppColor.textSecondary)
            .tracking(0.6)
    }
}

extension View {
    func fieldBox() -> some View {
        self
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(AppColor.backgroundAlt)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(AppColor.border, lineWidth: 1)
            )
    }
}

// MARK: - Chips

struct ChipPicker<T: Identifiable & Hashable>: View {
    let title: String?
    let items: [T]
    @Binding var selection: T
    let label: (T) -> String
    var icon: ((T) -> String)? = nil
    var accent: Color = AppColor.primary

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title = title { FieldLabel(title) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    ForEach(items) { item in
                        chip(item)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func chip(_ item: T) -> some View {
        let isSel = item == selection
        return Button(action: {
            Haptics.tap()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { selection = item }
        }) {
            HStack(spacing: 6) {
                if let icon = icon {
                    Image(systemName: icon(item)).font(.system(size: 13, weight: .bold))
                }
                Text(label(item)).font(.system(size: 14, weight: .bold, design: .rounded))
            }
            .foregroundColor(isSel ? .white : AppColor.textBody)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSel ? accent : AppColor.backgroundAlt)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSel ? accent : AppColor.border, lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Toggle / slider rows

struct AppToggleRow: View {
    let title: String
    var subtitle: String? = nil
    var icon: String? = nil
    @Binding var isOn: Bool
    var accent: Color = AppColor.primary

    var body: some View {
        HStack(spacing: 12) {
            if let icon = icon { IconBadge(icon: icon, color: accent, size: 34) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(AppFont.cardTitle).foregroundColor(AppColor.textHeading)
                if let subtitle = subtitle {
                    Text(subtitle).font(AppFont.caption).foregroundColor(AppColor.textSecondary)
                }
            }
            Spacer()
            Toggle("", isOn: $isOn).labelsHidden()
                .toggleStyle(SwitchToggleStyle(tint: accent))
        }
    }
}

struct AppSlider: View {
    let title: String
    @Binding var value: Double
    var range: ClosedRange<Double>
    var step: Double = 1
    var suffix: String = ""
    var accent: Color = AppColor.primary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                FieldLabel(title)
                Spacer()
                Text(NumberField.format(value) + (suffix.isEmpty ? "" : " \(suffix)"))
                    .font(AppFont.value)
                    .foregroundColor(accent)
            }
            Slider(value: $value, in: range, step: step)
                .accentColor(accent)
        }
    }
}

// MARK: - Stat pill

struct StatPill: View {
    let title: String
    let value: String
    var color: Color = AppColor.primary
    var icon: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                if let icon = icon {
                    Image(systemName: icon).font(.system(size: 11, weight: .bold)).foregroundColor(color)
                }
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .foregroundColor(AppColor.textSecondary)
                    .tracking(0.4)
            }
            Text(value)
                .font(.system(size: 19, weight: .heavy, design: .rounded))
                .foregroundColor(color)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(color.opacity(0.14))
        )
    }
}

// MARK: - Risk meter (the amber→ammonia scale)

struct RiskMeter: View {
    var index: Double            // 0…100
    var label: String = "Ammonia / caking risk"

    private var fraction: CGFloat {
        CGFloat(min(1, max(0.02, index / 100)))
    }
    private var level: RiskLevel { RiskLevel.from(index: index) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(label.uppercased())
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundColor(AppColor.textSecondary)
                    .tracking(0.5)
                Spacer()
                Text("\(Int(index.rounded()))")
                    .font(.system(size: 20, weight: .heavy, design: .monospaced))
                    .foregroundColor(level.color)
                Text("/ 100")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(AppColor.textSecondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(AppColor.backgroundDeep)
                    Capsule()
                        .fill(AppGradient.riskScale)
                        .frame(width: geo.size.width * fraction)
                    // Threshold ticks at 33 / 66.
                    ForEach([0.33, 0.66], id: \.self) { t in
                        Rectangle()
                            .fill(AppColor.card.opacity(0.7))
                            .frame(width: 2)
                            .offset(x: geo.size.width * CGFloat(t))
                    }
                }
            }
            .frame(height: 18)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: fraction)
            HStack(spacing: 6) {
                Image(systemName: level.icon).font(.system(size: 12, weight: .bold)).foregroundColor(level.color)
                Text(level.label).font(.system(size: 13, weight: .heavy, design: .rounded)).foregroundColor(level.color)
            }
        }
    }
}

// MARK: - Status badge

struct RiskBadge: View {
    let level: RiskLevel
    var body: some View {
        Text(level.short.uppercased())
            .font(.system(size: 10, weight: .heavy, design: .rounded))
            .tracking(0.5)
            .foregroundColor(.white)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Capsule().fill(level.color))
    }
}

struct MoistureBadge: View {
    let moisture: Moisture
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: moisture.icon).font(.system(size: 10, weight: .bold))
            Text(moisture.label.uppercased())
                .font(.system(size: 10, weight: .heavy, design: .rounded)).tracking(0.4)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(moisture.color))
    }
}

// MARK: - Value row

struct ValueRow: View {
    let label: String
    let value: String
    var color: Color = AppColor.textBody
    var strong: Bool = false
    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: strong ? 15 : 14, weight: strong ? .heavy : .semibold, design: .rounded))
                .foregroundColor(strong ? AppColor.textHeading : AppColor.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: strong ? 16 : 14, weight: .heavy, design: .rounded))
                .foregroundColor(color)
        }
    }
}

struct CounterRow: View {
    let title: String
    var subtitle: String? = nil
    var icon: String? = nil
    @Binding var value: Int
    var range: ClosedRange<Int>
    var accent: Color = AppColor.primary

    var body: some View {
        Stepper(value: $value, in: range) {
            HStack(spacing: 12) {
                if let icon = icon { IconBadge(icon: icon, color: accent, size: 34) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(AppFont.cardTitle).foregroundColor(AppColor.textHeading)
                    if let subtitle = subtitle {
                        Text(subtitle).font(AppFont.caption).foregroundColor(AppColor.textSecondary)
                    }
                }
                Spacer()
                Text("\(value)")
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundColor(accent)
            }
        }
    }
}

// MARK: - Banner / disclaimer

struct InfoBanner: View {
    let text: String
    var color: Color = AppColor.warn
    var icon: String = "exclamationmark.triangle.fill"
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).font(.system(size: 15, weight: .bold)).foregroundColor(color)
            Text(text).font(AppFont.body(13)).foregroundColor(AppColor.textBody)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.14)))
    }
}

struct DisclaimerNote: View {
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.textInactive)
            Text("Estimation only. LitterSense is a guide — use your own eyes and nose, and consult a vet for sick birds.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(AppColor.textInactive)
        }
        .padding(.top, 2)
    }
}

// MARK: - Empty state

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 44, weight: .regular))
                .foregroundColor(AppColor.primaryGlow)
            Text(title).font(AppFont.sectionTitle).foregroundColor(AppColor.textHeading)
            Text(message)
                .font(AppFont.body(14))
                .foregroundColor(AppColor.textSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle = actionTitle, let action = action {
                AppButton(title: actionTitle, icon: "plus", kind: .signal, fill: false, action: action)
                    .padding(.top, 4)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Screen background

struct ScreenBackground: View {
    var body: some View {
        AppGradient.appBackground.edgesIgnoringSafeArea(.all)
    }
}

// MARK: - Photo thumbnail helper

struct PhotoThumb: View {
    let file: String?
    var height: CGFloat = 140
    var corner: CGFloat = 12
    var body: some View {
        Group {
            if let ui = PhotoStore.load(file) {
                Image(uiImage: ui).resizable().scaledToFill()
                    .frame(height: height).frame(maxWidth: .infinity).clipped()
                    .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .fill(AppColor.backgroundAlt)
                        .frame(height: height)
                    VStack(spacing: 6) {
                        Image(systemName: "photo").font(.system(size: 30)).foregroundColor(AppColor.primaryGlow)
                        Text("No photo").font(AppFont.caption).foregroundColor(AppColor.textSecondary)
                    }
                }
            }
        }
    }
}

// MARK: - Haptics

enum Haptics {
    static func tap() {
        let g = UIImpactFeedbackGenerator(style: .light)
        g.impactOccurred()
    }
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}

// MARK: - PHPicker image picker bridge (iOS 14)

struct ImagePicker: UIViewControllerRepresentable {
    var onPicked: (UIImage) -> Void
    @Environment(\.presentationMode) private var presentationMode

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: ImagePicker
        init(_ parent: ImagePicker) { self.parent = parent }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            parent.presentationMode.wrappedValue.dismiss()
            guard let provider = results.first?.itemProvider,
                  provider.canLoadObject(ofClass: UIImage.self) else { return }
            provider.loadObject(ofClass: UIImage.self) { image, _ in
                if let img = image as? UIImage {
                    DispatchQueue.main.async { self.parent.onPicked(img) }
                }
            }
        }
    }
}

// MARK: - Share sheet bridge

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - PDF report builder

enum PDFReportBuilder {

    struct Section {
        var title: String
        var rows: [(String, String)]
    }

    static func makeReport(title: String, subtitle: String, sections: [Section], image: UIImage?) -> URL? {
        let pageW: CGFloat = 612, pageH: CGFloat = 792
        let bounds = CGRect(x: 0, y: 0, width: pageW, height: pageH)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("LitterSense-Report.pdf")

        do {
            try renderer.writePDF(to: url) { ctx in
                ctx.beginPage()
                var y: CGFloat = 48
                let left: CGFloat = 44
                let contentW = pageW - left * 2

                draw(title, font: .systemFont(ofSize: 26, weight: .heavy),
                     color: UIColor(hexString: "#3A2A14"), x: left, y: &y, width: contentW)
                draw(subtitle, font: .systemFont(ofSize: 13, weight: .medium),
                     color: UIColor(hexString: "#6E5A3A"), x: left, y: &y, width: contentW)
                y += 8
                drawRule(ctx: ctx, x: left, y: y, width: contentW); y += 14

                if let image = image {
                    let maxH: CGFloat = 150
                    let ratio = image.size.width / max(1, image.size.height)
                    let h = min(maxH, image.size.height)
                    let w = min(contentW, h * ratio)
                    image.draw(in: CGRect(x: left, y: y, width: w, height: h))
                    y += h + 16
                }

                for section in sections {
                    if y > pageH - 120 { ctx.beginPage(); y = 48 }
                    draw(section.title, font: .systemFont(ofSize: 16, weight: .bold),
                         color: UIColor(hexString: "#B97C1A"), x: left, y: &y, width: contentW)
                    y += 2
                    for row in section.rows {
                        if y > pageH - 60 { ctx.beginPage(); y = 48 }
                        let key = NSAttributedString(string: row.0, attributes: [
                            .font: UIFont.systemFont(ofSize: 12, weight: .semibold),
                            .foregroundColor: UIColor(hexString: "#6E5A3A")])
                        let val = NSAttributedString(string: row.1, attributes: [
                            .font: UIFont.systemFont(ofSize: 12, weight: .bold),
                            .foregroundColor: UIColor(hexString: "#3A2A14")])
                        key.draw(at: CGPoint(x: left, y: y))
                        val.draw(at: CGPoint(x: left + 250, y: y))
                        y += 20
                    }
                    y += 12
                }

                if y > pageH - 90 { ctx.beginPage(); y = 48 }
                drawRule(ctx: ctx, x: left, y: y, width: contentW); y += 12
                draw("Estimation only. LitterSense is a management guide, not a veterinary diagnosis. Consult a vet for sick birds.",
                     font: .italicSystemFont(ofSize: 10),
                     color: UIColor(hexString: "#A08A66"), x: left, y: &y, width: contentW)
            }
            return url
        } catch {
            print("PDF error \(error)")
            return nil
        }
    }

    private static func draw(_ text: String, font: UIFont, color: UIColor,
                             x: CGFloat, y: inout CGFloat, width: CGFloat) {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byWordWrapping
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
        let attr = NSAttributedString(string: text, attributes: attrs)
        let rect = attr.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                     options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        attr.draw(with: CGRect(x: x, y: y, width: width, height: ceil(rect.height)),
                  options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        y += ceil(rect.height) + 4
    }

    private static func drawRule(ctx: UIGraphicsPDFRendererContext, x: CGFloat, y: CGFloat, width: CGFloat) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: x, y: y))
        path.addLine(to: CGPoint(x: x + width, y: y))
        UIColor(hexString: "#DCC9A8").setStroke()
        path.lineWidth = 1
        path.stroke()
    }
}
