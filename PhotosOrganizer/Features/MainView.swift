import SwiftUI

/// Sidebar of cleaners, the chosen one in the middle, the staging tray on the right.
/// Plain SwiftUI columns on purpose: NavigationSplitView with an inspector fell into an AppKit
/// constraint loop at some window widths and crashed ("more Update Constraints passes than views").
struct MainView: View {
    enum Section: Hashable { case dashboard, junk, duplicates, similar, tuning }

    @Environment(Cleanup.self) private var cleanup
    @State private var section = Section.dashboard
    @State private var showTray = true

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 184)
                .background(.paper2)
            divider

            Group {
                switch section {
                case .dashboard: DashboardView()
                case .junk: JunkView()
                case .duplicates: ClustersView(kind: .duplicate)
                case .similar: ClustersView(kind: .similar)
                case .tuning:
                    #if DEBUG
                    SimilarityDebugView()
                    #else
                    DashboardView()
                    #endif
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if showTray {
                divider
                TrayView().frame(width: 320)
            }
        }
        .background(.paper)
    }

    private var divider: some View {
        Rectangle().fill(.hairline).frame(width: DS.Stroke.hairline)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            item("Dashboard", .dashboard)
            item("Junk", .junk, count: cleanup.junk.count)
            item("Duplicates", .duplicates, count: cleanup.duplicates.count)
            item("Similar shots", .similar, count: cleanup.similar.count)
            #if DEBUG
            item("Similarity debug", .tuning)
            #endif
            Spacer()
            Button(showTray ? "Hide tray" : "Show tray · \(cleanup.staged.count.formatted())") {
                showTray.toggle()
            }
            .buttonStyle(.quiet)
            .keyboardShortcut("t", modifiers: [.command, .option])
            .help("Show or hide the staging tray (⌥⌘T)")
        }
        .padding(.horizontal, DS.Space.m)
        .padding(.top, DS.Space.xxxl) // clear of the window's traffic lights
        .padding(.bottom, DS.Space.l)
    }

    private func item(_ title: String, _ target: Section, count: Int? = nil) -> some View {
        let selected = section == target
        return Button { section = target } label: {
            HStack {
                Text(title).font(DS.Typeface.label)
                Spacer()
                if let count, count > 0 {
                    Text(count.formatted()).font(DS.Typeface.technical)
                }
            }
            .foregroundStyle(selected ? .ink : .muted)
            .padding(.horizontal, DS.Space.m)
            .padding(.vertical, DS.Space.s)
            .background(selected ? .paper : .clear, in: .rect(cornerRadius: DS.Radius.m))
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: DS.Radius.m).strokeBorder(.hairline, lineWidth: DS.Stroke.hairline)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
