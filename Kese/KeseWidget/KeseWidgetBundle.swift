import SwiftUI
import WidgetKit

@main
struct KeseWidgetBundle: WidgetBundle {
    var body: some Widget {
        SummaryWidget()
        QuickAddWidget()
    }
}
