//
//  ContentView.swift
//  LitterSense
//
//  Root flow (Splash → Onboarding on first launch → Main) plus the
//  custom tab shell and shared building blocks used across every screen.
//  Everything here is iOS 14 compatible.
//

import SwiftUI

// MARK: - Root flow

struct RootView: View {
    @EnvironmentObject var data: AppData
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    private enum Phase { case splash, onboarding, main }
    @State private var phase: Phase = .splash

    var body: some View {
        ZStack {
            switch phase {
            case .splash:
                LaunchView {
                    withAnimation(.easeInOut(duration: 0.5)) {
                        phase = hasCompletedOnboarding ? .main : .onboarding
                    }
                }
                .transition(.opacity)

            case .onboarding:
                OnboardingView {
                    hasCompletedOnboarding = true
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                        phase = .main
                    }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))

            case .main:
                MainTabView()
                    .transition(.opacity)
            }
        }
    }
}

// MARK: - Tabs

enum AppTab: Int, CaseIterable, Identifiable {
    case board, cycle, care, reports, settings
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .board: return "Board"
        case .cycle: return "Cycle"
        case .care: return "Care"
        case .reports: return "Reports"
        case .settings: return "Settings"
        }
    }
    /// All icons are iOS-13-era SF Symbols, guaranteed on iOS 14.
    var icon: String {
        switch self {
        case .board: return "square.grid.2x2.fill"
        case .cycle: return "arrow.triangle.2.circlepath"
        case .care: return "leaf.fill"
        case .reports: return "doc.text.fill"
        case .settings: return "gearshape.fill"
        }
    }
    var accent: Color {
        switch self {
        case .board: return AppColor.primary
        case .cycle: return AppColor.secondary
        case .care: return AppColor.tertiary
        case .reports: return AppColor.signal
        case .settings: return AppColor.primary
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject var data: AppData
    @State private var tab: AppTab = .board

    var body: some View {
        ZStack(alignment: .bottom) {
            // A switch keeps only the live tab mounted, so per-screen
            // animations are torn down cleanly when you move away.
            Group {
                switch tab {
                case .board:    LitterBoardTabView()
                case .cycle:    CycleTabView()
                case .care:     CareTabView()
                case .reports:  ReportsTabView()
                case .settings: SettingsTabView()
                }
            }
            .edgesIgnoringSafeArea(.bottom)

            CustomTabBar(selection: $tab)
        }
    }
}

// MARK: - Custom tab bar

struct CustomTabBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                tabButton(tab)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(AppColor.card)
                .shadow(color: Color.black.opacity(0.35), radius: 16, x: 0, y: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(AppColor.border, lineWidth: 1)
        )
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSel = tab == selection
        return Button(action: {
            Haptics.tap()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { selection = tab }
        }) {
            VStack(spacing: 3) {
                Image(systemName: tab.icon)
                    .font(.system(size: 16, weight: .bold))
                    .frame(height: 20)
                Text(tab.title)
                    .font(.system(size: 9.5, weight: .heavy, design: .rounded))
            }
            .foregroundColor(isSel ? .white : AppColor.textInactive)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSel ? tab.accent : Color.clear)
                    .shadow(color: isSel ? tab.accent.opacity(0.4) : .clear, radius: 8, x: 0, y: 4)
            )
            .scaleEffect(isSel ? 1.0 : 0.96)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Shared layout helpers

func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

/// Standard scrolling form screen: themed background, tap-to-dismiss
/// keyboard, and bottom padding that clears the floating tab bar.
struct FormScreen<Content: View>: View {
    let title: String
    var displayMode: NavigationBarItem.TitleDisplayMode = .inline
    var spacing: CGFloat = 16
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            ScreenBackground()
                .onTapGesture { hideKeyboard() }
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: spacing) {
                    content()
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 116)   // clears the custom tab bar
            }
        }
        .navigationBarTitle(title, displayMode: displayMode)
    }
}

/// NavigationLink styled to look exactly like `AppButton`.
struct LinkButton<Destination: View>: View {
    let title: String
    var icon: String? = nil
    var kind: AppButtonKind = .primary
    var fill: Bool = true
    let destination: Destination

    init(_ title: String, icon: String? = nil, kind: AppButtonKind = .primary,
         fill: Bool = true, @ViewBuilder destination: () -> Destination) {
        self.title = title
        self.icon = icon
        self.kind = kind
        self.fill = fill
        self.destination = destination()
    }

    var body: some View {
        NavigationLink(destination: destination) {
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
                RoundedRectangle(cornerRadius: 15, style: .continuous).fill(kind.bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(kind == .ghost ? AppColor.border : Color.clear, lineWidth: 1.2)
            )
            .shadow(color: kind.bg.opacity(kind == .ghost ? 0 : 0.30), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

/// A row that pushes a destination, styled like a list cell.
struct NavRow<Destination: View>: View {
    let title: String
    var subtitle: String? = nil
    let icon: String
    var color: Color = AppColor.primary
    let destination: Destination

    init(_ title: String, subtitle: String? = nil, icon: String, color: Color = AppColor.primary,
         @ViewBuilder destination: () -> Destination) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.color = color
        self.destination = destination()
    }

    var body: some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 12) {
                IconBadge(icon: icon, color: color, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(AppFont.cardTitle).foregroundColor(AppColor.textHeading)
                    if let subtitle = subtitle {
                        Text(subtitle).font(AppFont.caption).foregroundColor(AppColor.textSecondary).lineLimit(1)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.textInactive)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(AppColor.card))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(AppColor.border, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }
}

/// Horizontal zone selector used by per-zone tabs.
struct ZoneSelector: View {
    @EnvironmentObject var data: AppData

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldLabel("Active zone")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    ForEach(data.zones) { zone in
                        chip(zone)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func chip(_ zone: Zone) -> some View {
        let isSel = zone.id == data.selectedZoneID
        return Button(action: {
            Haptics.tap()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                data.selectedZoneID = zone.id
            }
        }) {
            HStack(spacing: 6) {
                Image(systemName: zone.material.icon).font(.system(size: 12, weight: .bold))
                Text(zone.name).font(.system(size: 14, weight: .bold, design: .rounded)).lineLimit(1)
            }
            .foregroundColor(isSel ? .white : AppColor.textBody)
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSel ? AppColor.primary : AppColor.backgroundAlt)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSel ? AppColor.primary : AppColor.border, lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

/// Shown by per-zone tabs when there are no zones yet.
struct NoZoneView: View {
    var onCreate: () -> Void
    var body: some View {
        FormScreen(title: "") {
            EmptyStateView(
                icon: "square.grid.2x2.fill",
                title: "No zones yet",
                message: "Add a floor zone on the Board tab to start assessing litter health.",
                actionTitle: "Add a Zone",
                action: onCreate)
            .padding(.top, 60)
        }
    }
}

struct MissingZoneCard: View {
    var body: some View {
        FormScreen(title: "Zone") {
            EmptyStateView(icon: "questionmark.circle",
                           title: "Zone not found",
                           message: "This zone may have been deleted. Go back and pick another.")
            .padding(.top, 50)
        }
    }
}

// MARK: - Toast

struct ToastModifier: ViewModifier {
    @Binding var message: String?

    func body(content: Content) -> some View {
        ZStack {
            content
            if let message = message {
                VStack {
                    Spacer()
                    HStack(spacing: 9) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(AppColor.ok)
                        Text(message)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(AppColor.textHeading)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(
                        Capsule().fill(AppColor.card)
                            .shadow(color: Color.black.opacity(0.3), radius: 14, x: 0, y: 6)
                    )
                    .overlay(Capsule().stroke(AppColor.border, lineWidth: 1))
                    .padding(.bottom, 130)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(2)
            }
        }
    }
}

extension View {
    func toast(_ message: Binding<String?>) -> some View {
        modifier(ToastModifier(message: message))
    }
}

func flashToast(_ binding: Binding<String?>, _ text: String) {
    Haptics.success()
    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { binding.wrappedValue = text }
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
        withAnimation(.easeInOut(duration: 0.3)) { binding.wrappedValue = nil }
    }
}

// MARK: - Date helpers

enum Fmt {
    static let date: DateFormatter = {
        let f = DateFormatter(); f.dateStyle = .medium; f.timeStyle = .none; return f
    }()
    static let dateTime: DateFormatter = {
        let f = DateFormatter(); f.dateStyle = .medium; f.timeStyle = .short; return f
    }()
    static func relative(_ date: Date) -> String {
        let days = RiskEngine.daysBetween(date, Date())
        if days == 0 { return "today" }
        if days == 1 { return "yesterday" }
        return "\(days) days ago"
    }
    static func days(_ n: Int) -> String {
        if n < 0 { return "\(-n)d overdue" }
        if n == 0 { return "due today" }
        return "in \(n)d"
    }
}
