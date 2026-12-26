import SwiftUI
import WidgetKit

@main
struct GlanceETAWidgetBundle: WidgetBundle {
    var body: some Widget {
        ETAWidget()
        TripLiveActivity()
    }
}
