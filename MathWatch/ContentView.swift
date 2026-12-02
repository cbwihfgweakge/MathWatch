import SwiftUI

struct ContentView: View {
    @EnvironmentObject var state: CalcState
    @EnvironmentObject var router: TabRouter

    var body: some View {
        TabView(selection: $router.selected) {
            NavigationView {
                CalculatorView()
            }
            .tabItem { Label("计算", systemImage: "number") }
            .tag(0)

            NavigationView {
                PlotView()
            }
            .tabItem { Label("图像", systemImage: "chart.xyaxis.line") }
            .tag(1)

            NavigationView {
                HistoryView()
            }
            .tabItem { Label("历史", systemImage: "clock") }
            .tag(2)

            NavigationView {
                AboutView()
            }
            .tabItem { Label("说明", systemImage: "info.circle") }
            .tag(3)
        }
    }
}
