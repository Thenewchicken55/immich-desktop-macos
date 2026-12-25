import AppKit
import MapKit
import SwiftUI

/// Lightweight macOS 13 fallback for `SwiftUI.ContentUnavailableView`.
struct CompatContentUnavailableView: View {
  private let title: String
  private let systemImage: String
  private let description: Text?

  init(_ title: String, systemImage: String, description: Text? = nil) {
    self.title = title
    self.systemImage = systemImage
    self.description = description
  }

  var body: some View {
    VStack(spacing: 12) {
      Image(systemName: systemImage)
        .font(.system(size: 40))
        .foregroundStyle(.secondary)
      Text(title)
        .font(.title3.weight(.semibold))
      if let description {
        description
          .font(.callout)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
      }
    }
    .padding(24)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

/// Read-only MapKit pin view compatible with macOS 13+.
struct CompatPinMapView: NSViewRepresentable {
  let coordinate: CLLocationCoordinate2D

  func makeNSView(context: Context) -> MKMapView {
    let mapView = MKMapView()
    mapView.isZoomEnabled = false
    mapView.isScrollEnabled = false
    mapView.isRotateEnabled = false
    mapView.isPitchEnabled = false
    return mapView
  }

  func updateNSView(_ mapView: MKMapView, context: Context) {
    let region = MKCoordinateRegion(
      center: coordinate,
      span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
    )
    mapView.setRegion(region, animated: false)
    mapView.removeAnnotations(mapView.annotations)
    let annotation = MKPointAnnotation()
    annotation.coordinate = coordinate
    mapView.addAnnotation(annotation)
  }
}

/// Interactive MapKit pin-picker view compatible with macOS 13+.
struct CompatSelectableMapView: NSViewRepresentable {
  @Binding var selectedCoordinate: CLLocationCoordinate2D?
  @Binding var targetRegion: MKCoordinateRegion?

  func makeCoordinator() -> Coordinator {
    Coordinator(self)
  }

  func makeNSView(context: Context) -> MKMapView {
    let mapView = MKMapView()
    let click = NSClickGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleClick(_:)))
    mapView.addGestureRecognizer(click)
    if let region = targetRegion {
      mapView.setRegion(region, animated: false)
    }
    return mapView
  }

  func updateNSView(_ mapView: MKMapView, context: Context) {
    if let region = targetRegion {
      mapView.setRegion(region, animated: true)
      DispatchQueue.main.async {
        targetRegion = nil
      }
    }
    mapView.removeAnnotations(mapView.annotations)
    if let selectedCoordinate {
      let annotation = MKPointAnnotation()
      annotation.coordinate = selectedCoordinate
      annotation.title = "Selected Location"
      mapView.addAnnotation(annotation)
    }
  }

  @MainActor
  final class Coordinator: NSObject {
    var parent: CompatSelectableMapView

    init(_ parent: CompatSelectableMapView) {
      self.parent = parent
    }

    @objc func handleClick(_ gesture: NSClickGestureRecognizer) {
      guard let mapView = gesture.view as? MKMapView else { return }
      let point = gesture.location(in: mapView)
      let coordinate = mapView.convert(point, toCoordinateFrom: mapView)
      parent.selectedCoordinate = coordinate
    }
  }
}

extension View {
  @ViewBuilder
  func focusEffectDisabledCompat() -> some View {
    if #available(macOS 14.0, *) {
      self.focusEffectDisabled()
    } else {
      self
    }
  }

  func onKeyDownMonitor(
    isActive: Bool,
    handler: @escaping (NSEvent) -> Bool
  ) -> some View {
    modifier(KeyDownMonitorModifier(isActive: isActive, handler: handler))
  }
}

private struct KeyDownMonitorModifier: ViewModifier {
  let isActive: Bool
  let handler: (NSEvent) -> Bool
  @State private var monitor: Any?

  func body(content: Content) -> some View {
    content
      .onAppear { updateMonitor() }
      .onChange(of: isActive) { _ in updateMonitor() }
      .onDisappear { removeMonitor() }
  }

  private func updateMonitor() {
    removeMonitor()
    guard isActive else { return }
    monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { event in
      handler(event) ? nil : event
    }
  }

  private func removeMonitor() {
    if let monitor {
      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }
  }
}
