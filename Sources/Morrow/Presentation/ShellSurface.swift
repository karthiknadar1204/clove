import SwiftUI
import MorrowCore

struct ShellSurface: View {
    let screen: ScreenID
    @Bindable var session: ShellSession
    var companion = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            let permissionRequest = session.presentsPermissionRequest(screen)
            if permissionRequest {
                Color.clear.frame(height: 16).measurePopoverHeight(for: screen)
            } else {
                ShellHeader(session: session, companion: companion).measurePopoverHeight(for: screen)
            }
            if session.showNotice && !permissionRequest {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Not available in this build").morrowFont(12, weight: .semibold)
                    Text(session.notice).morrowFont(11).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("shell.notice")
                    Button("OK") { session.showNotice = false }
                        .buttonStyle(MorrowButtonStyle())
                        .accessibilityLabel("Dismiss feature availability notice")
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(14)
                .background(Palette(scheme).tint, in: .rect(cornerRadius: 12))
                .padding(.horizontal, 16).padding(.bottom, 10).measurePopoverHeight(for: screen)
            }
            if session.local != nil, [.today, .month, .rooms, .empty, .offline, .tomorrow].contains(screen) {
                MainTabs(screen: screen, session: session)
                    .padding(.horizontal, 16).padding(.bottom, 11).measurePopoverHeight(for: screen)
            }
            ScrollView {
                ScreenContent(screen: screen, session: session)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .padding(.horizontal, 16).padding(.top, 1).padding(.bottom, 14)
                    .measurePopoverHeight(for: screen)
            }
            .defaultScrollAnchor(.top)
            .id(screen)
            if let workspace = session.local, [.today, .empty, .offline].contains(session.allowedScreen(screen)),
               session.hasCompletedOnboarding, !workspace.isLoading, workspace.store != nil {
                LocalAgendaActions(session: session)
                    .padding(.horizontal, 16).padding(.bottom, 9)
                    .padding(.top, 7).background(Palette(scheme).paper)
                    .overlay(alignment: .top) { Divider().overlay(Palette(scheme).line) }
                    .measurePopoverHeight(for: screen)
            }
            if let fixtureLabel = session.fixtureLabel {
                Text(fixtureLabel)
                    .morrowFont(9, weight: .medium).tracking(0.6)
                    .foregroundStyle(Palette(scheme).muted)
                    .frame(maxWidth: .infinity).padding(.vertical, 7)
                    .background(Palette(scheme).soft)
                    .accessibilityIdentifier("development.fixture-label").measurePopoverHeight(for: screen)
            }
        }
        .onPreferenceChange(PopoverHeightKey.self) { heights in
            if !companion, let height = heights[screen] { session.onContentHeight?(screen, height) }
        }
        .morrowFont(13).foregroundStyle(Palette(scheme).ink)
        .background(Palette(scheme).paper)
        .tint(Palette(scheme).accent)
        .pickerHost(session.picker)
        .environment(\.morrowTextScale, max(session.textScale, session.attention?.agendaDensity == .large ? 1.2 : 1))
        .preferredColorScheme(session.appearance.colorScheme)
    }
}
