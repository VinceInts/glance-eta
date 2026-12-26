import GlanceCore
import MapKit
import SwiftUI

struct PlacesView: View {
    @EnvironmentObject private var session: TripSession
    @State private var query = ""
    @State private var results: [Destination] = []
    @State private var searchFailed = false
    @State private var places = SharedStore().places
    @State private var picked: Destination?

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        List {
            if let message = session.message {
                Text(message).foregroundStyle(.secondary)
            }
            if trimmedQuery.isEmpty {
                Section("Your places") {
                    ForEach(places) { row($0) }
                        .onDelete { offsets in
                            places.remove(atOffsets: offsets)
                            SharedStore().places = places
                        }
                }
            } else {
                ForEach(results) { row($0) }
            }
        }
        .overlay {
            if trimmedQuery.isEmpty && places.isEmpty {
                ContentUnavailableView(
                    "Where are you headed?",
                    systemImage: "car.fill",
                    description: Text("Search for a place. It will be saved here for next time.")
                )
            } else if searchFailed {
                ContentUnavailableView.search(text: trimmedQuery)
            }
        }
        .navigationTitle("GlanceETA")
        .searchable(
            text: $query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search for a place or address"
        )
        .task(id: trimmedQuery) { await search() }
        .sheet(item: $picked) { PlanSheet(destination: $0) }
    }

    private func row(_ place: Destination) -> some View {
        Button {
            picked = place
        } label: {
            VStack(alignment: .leading) {
                Text(place.name).foregroundStyle(Color.primary)
                if !place.address.isEmpty {
                    Text(place.address).font(.subheadline).foregroundStyle(Color.secondary)
                }
            }
        }
    }

    private func search() async {
        searchFailed = false
        guard !trimmedQuery.isEmpty else {
            results = []
            return
        }
        // Wait for a pause in typing; a new keystroke cancels this task.
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmedQuery
        if let near = CLLocationManager().location {
            request.region = MKCoordinateRegion(
                center: near.coordinate, latitudinalMeters: 50_000, longitudinalMeters: 50_000
            )
        }
        let response = try? await MKLocalSearch(request: request).start()
        guard !Task.isCancelled else { return }

        var seen = Set<String>()
        results = (response?.mapItems ?? []).map { item in
            Destination(
                name: item.name ?? "Unnamed place",
                address: item.placemark.title ?? "",
                coordinate: Coordinate(
                    latitude: item.placemark.coordinate.latitude,
                    longitude: item.placemark.coordinate.longitude
                )
            )
        }
        .filter { seen.insert($0.id).inserted }
        searchFailed = results.isEmpty
    }
}

struct PlanSheet: View {
    let destination: Destination

    @EnvironmentObject private var session: TripSession
    @Environment(\.dismiss) private var dismiss
    @State private var hasDeadline = false
    @State private var time = Date.now.addingTimeInterval(3600)
    @AppStorage("bufferMinutes") private var bufferMinutes = 5

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Arrive by a set time", isOn: $hasDeadline.animation())
                    if hasDeadline {
                        DatePicker("Arrive by", selection: $time, displayedComponents: .hourAndMinute)
                        Stepper("Extra time: \(bufferMinutes) min", value: $bufferMinutes, in: 0...60, step: 5)
                    }
                } footer: {
                    if hasDeadline {
                        Text("Extra time covers parking and walking in.")
                    }
                }
            }
            .navigationTitle(destination.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        dismiss()
                        session.start(TripPlan(
                            destination: destination,
                            arriveBy: hasDeadline ? TripMath.nextOccurrence(of: time, after: .now) : nil,
                            buffer: hasDeadline ? TimeInterval(bufferMinutes * 60) : 0
                        ))
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
