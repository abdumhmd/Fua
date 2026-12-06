import SwiftUI

/// Sidebar of cleaners, the chosen one in the middle, the staging tray on the right.
struct MainView: View {
    enum Section: Hashable { case dashboard, junk }

    @Environment(Cleanup.self) private var cleanup
    @State private var section: Section? = .dashboard
    @State private var showTray = true

    var body: some View {
        NavigationSplitView {
            List(selection: $section) {
                Text("Dashboard").tag(Section.dashboard)
                Text("Junk").badge(cleanup.junk.count).tag(Section.junk)
            }
            .font(DS.Typeface.label)
            .navigationSplitViewColumnWidth(min: 160, ideal: 184, max: 240)
        } detail: {
            Group {
                switch section {
                case .junk: JunkView()
                default: DashboardView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.paper)
        }
        .inspector(isPresented: $showTray) {
            TrayView().inspectorColumnWidth(min: 280, ideal: 320, max: 420)
        }
        .toolbar {
            ToolbarItem {
                Button { showTray.toggle() } label: {
                    Label("Staging Tray", systemImage: "tray")
                }
                .help("Show or hide the staging tray")
            }
        }
    }
}
