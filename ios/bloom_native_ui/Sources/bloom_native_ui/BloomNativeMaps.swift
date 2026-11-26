import CoreLocation
import MapKit
import SwiftUI
import UIKit

/// Called before the legacy system-view dispatcher so MapKit's implementations
/// can evolve independently from unrelated picker and sheet code.
@MainActor
func bloomNativeMapsView(node: BloomTreeNode, model: BloomPropsModel) -> AnyView? {
    switch node.type {
    case "system.map": return AnyView(BloomNativeMapView(node: node, model: model))
    case "system.lookAround": return AnyView(BloomNativeLookAround(node: node, model: model))
    default: return nil
    }
}

private enum BloomMapRegionUpdate: Equatable {
    case unchanged
    case liveEcho
    case programmatic
}

private struct BloomNativeMapView: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel

    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

    func makeUIView(context: Context) -> BloomMapHostView {
        let host = BloomMapHostView()
        context.coordinator.host = host
        host.mapView.delegate = context.coordinator
        context.coordinator.update(node: node, model: model, host: host)
        return host
    }

    func updateUIView(_ host: BloomMapHostView, context: Context) {
        context.coordinator.update(node: node, model: model, host: host)
    }

    static func dismantleUIView(_ host: BloomMapHostView, coordinator: Coordinator) {
        coordinator.stop()
        host.mapView.delegate = nil
        host.mapView.showsUserLocation = false
    }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate, @preconcurrency CLLocationManagerDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        weak var host: BloomMapHostView?
        private let locationManager = CLLocationManager()
        private var lastRegion: MKCoordinateRegion?
        private var lastRequestedRegion: MKCoordinateRegion?
        private var lastCameraSignature: String?
        private var lastTrackingSignature: String?
        private var didRequestAuthorization = false
        private var previousAuthorizationRequest = false
        private var lastPublishedAuthorization: String?
        private var lastLocationErrorSignature: String?
        private var overlayEntries: [String: (signature: String, overlay: MKOverlay)] = [:]
        private var overlayStyles: [ObjectIdentifier: BloomMapOverlayStyle] = [:]

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
            super.init()
            locationManager.delegate = self
        }

        func update(node: BloomTreeNode, model: BloomPropsModel, host: BloomMapHostView) {
            self.node = node
            self.model = model
            self.host = host
            let map = host.mapView
            configureDisplay(map)
            let regionUpdate = updateRegion(map)
            updateCamera(map, regionUpdate: regionUpdate)
            updateAnnotations(map)
            updateOverlays(map)
            updateLocation(map)
            updateControls(host)
        }

        private func configureDisplay(_ map: MKMapView) {
            switch node.string("style", "standard") {
            case "mutedStandard": map.mapType = .mutedStandard
            case "satellite": map.mapType = .satellite
            case "hybrid": map.mapType = .hybrid
            case "satelliteFlyover": map.mapType = .satelliteFlyover
            case "hybridFlyover": map.mapType = .hybridFlyover
            default: map.mapType = .standard
            }
            map.showsTraffic = node.bool("showsTraffic")
            map.showsBuildings = node.bool("showsBuildings", true)
            map.pointOfInterestFilter = pointOfInterestFilter()
        }

        private func pointOfInterestFilter() -> MKPointOfInterestFilter {
            switch node.string("poiMode", "all") {
            case "none": return .excludingAll
            case "categories":
                let categories = (node.props["poiCategories"] as? [String] ?? [])
                    .compactMap(Self.pointOfInterestCategory)
                return categories.isEmpty ? .excludingAll : MKPointOfInterestFilter(including: categories)
            default: return .includingAll
            }
        }

        private static func pointOfInterestCategory(_ value: String) -> MKPointOfInterestCategory? {
            switch value {
            case "amusementPark": return .amusementPark
            case "aquarium": return .aquarium
            case "atm": return .atm
            case "airport": return .airport
            case "bakery": return .bakery
            case "bank": return .bank
            case "beach": return .beach
            case "brewery": return .brewery
            case "cafe": return .cafe
            case "campground": return .campground
            case "carRental": return .carRental
            case "evCharger": return .evCharger
            case "fitnessCenter": return .fitnessCenter
            case "foodMarket": return .foodMarket
            case "fireStation": return .fireStation
            case "gasStation": return .gasStation
            case "hospital": return .hospital
            case "hotel": return .hotel
            case "laundry": return .laundry
            case "library": return .library
            case "marina": return .marina
            case "movieTheater": return .movieTheater
            case "museum": return .museum
            case "nationalPark": return .nationalPark
            case "nightlife": return .nightlife
            case "park": return .park
            case "parking": return .parking
            case "pharmacy": return .pharmacy
            case "police": return .police
            case "postOffice": return .postOffice
            case "publicTransport": return .publicTransport
            case "restaurant": return .restaurant
            case "restroom": return .restroom
            case "school": return .school
            case "stadium": return .stadium
            case "store": return .store
            case "theater": return .theater
            case "university": return .university
            case "winery": return .winery
            case "zoo": return .zoo
            case "animalService", "automotiveRepair", "baseball", "basketball", "beauty",
                "bowling", "castle", "conventionCenter", "distillery", "fairground",
                "fishing", "fortress", "golf", "goKart", "hiking", "kayaking", "landmark",
                "mailbox", "miniGolf", "musicVenue", "nationalMonument", "planetarium",
                "rockClimbing", "rvPark", "skatePark", "skating", "skiing", "soccer", "spa",
                "surfing", "swimming", "tennis", "volleyball":
                if #available(iOS 18.0, *) { return pointOfInterestCategory18(value) }
                return nil
            default: return nil
            }
        }

        @available(iOS 18.0, *)
        private static func pointOfInterestCategory18(_ value: String) -> MKPointOfInterestCategory? {
            switch value {
            case "animalService": return .animalService
            case "automotiveRepair": return .automotiveRepair
            case "baseball": return .baseball
            case "basketball": return .basketball
            case "beauty": return .beauty
            case "bowling": return .bowling
            case "castle": return .castle
            case "conventionCenter": return .conventionCenter
            case "distillery": return .distillery
            case "fairground": return .fairground
            case "fishing": return .fishing
            case "fortress": return .fortress
            case "golf": return .golf
            case "goKart": return .goKart
            case "hiking": return .hiking
            case "kayaking": return .kayaking
            case "landmark": return .landmark
            case "mailbox": return .mailbox
            case "miniGolf": return .miniGolf
            case "musicVenue": return .musicVenue
            case "nationalMonument": return .nationalMonument
            case "planetarium": return .planetarium
            case "rockClimbing": return .rockClimbing
            case "rvPark": return .rvPark
            case "skatePark": return .skatePark
            case "skating": return .skating
            case "skiing": return .skiing
            case "soccer": return .soccer
            case "spa": return .spa
            case "surfing": return .surfing
            case "swimming": return .swimming
            case "tennis": return .tennis
            case "volleyball": return .volleyball
            default: return nil
            }
        }

        private func updateRegion(_ map: MKMapView) -> BloomMapRegionUpdate {
            let center = CLLocationCoordinate2D(
                latitude: node.number("latitude", 0), longitude: node.number("longitude", 0))
            let span = MKCoordinateSpan(
                latitudeDelta: min(max(node.number("latitudeDelta", 0.08), 0.001), 180),
                longitudeDelta: min(max(node.number("longitudeDelta", 0.08), 0.001), 360))
            let requested = MKCoordinateRegion(center: center, span: span)
            guard !sameRegion(lastRequestedRegion, requested) else { return .unchanged }
            if sameRegion(lastRegion, requested) {
                // A controlled Dart region echo already matches the live map.
                // Record the new prop value without starting another animation.
                lastRequestedRegion = requested
                return .liveEcho
            }
            map.setRegion(requested, animated: lastRegion != nil)
            lastRegion = requested
            lastRequestedRegion = requested
            return .programmatic
        }

        private func updateCamera(_ map: MKMapView, regionUpdate: BloomMapRegionUpdate) {
            guard node.props["cameraPitch"] != nil
                || node.props["cameraHeading"] != nil
                || node.props["cameraDistance"] != nil
            else {
                lastCameraSignature = nil
                return
            }
            let signature = "\(node.props["cameraPitch"] ?? NSNull()):\(node.props["cameraHeading"] ?? NSNull()):\(node.props["cameraDistance"] ?? NSNull())"
            let optionsChanged = signature != lastCameraSignature
            guard optionsChanged || regionUpdate == .programmatic else { return }
            lastCameraSignature = signature

            let center: CLLocationCoordinate2D
            if regionUpdate == .programmatic {
                center = CLLocationCoordinate2D(
                    latitude: node.number("latitude", 0),
                    longitude: node.number("longitude", 0))
            } else {
                center = map.camera.centerCoordinate
            }
            let pitch = min(max(node.number("cameraPitch", map.camera.pitch), 0), 90)
            let heading = min(max(node.number("cameraHeading", map.camera.heading), 0), 359.999)
            let defaultDistance = max(500, node.number("latitudeDelta", 0.08) * 111_000)
            let existingDistance = map.camera.altitude > 0 ? map.camera.altitude : defaultDistance
            let fallbackDistance = regionUpdate == .programmatic ? defaultDistance : existingDistance
            let distance = max(100, node.number("cameraDistance", fallbackDistance))
            let camera = MKMapCamera(
                lookingAtCenter: center,
                fromDistance: distance,
                pitch: pitch,
                heading: heading)
            map.setCamera(camera, animated: map.camera.pitch != 0 || map.camera.heading != 0)
        }

        private func sameRegion(_ lhs: MKCoordinateRegion?, _ rhs: MKCoordinateRegion) -> Bool {
            guard let lhs else { return false }
            return lhs.center.latitude == rhs.center.latitude
                && lhs.center.longitude == rhs.center.longitude
                && lhs.span.latitudeDelta == rhs.span.latitudeDelta
                && lhs.span.longitudeDelta == rhs.span.longitudeDelta
        }

        private func updateAnnotations(_ map: MKMapView) {
            let entries = node.props["annotations"] as? [[String: Any]] ?? []
            let old = map.annotations.compactMap { $0 as? BloomNativeMapAnnotationObject }
            let newIDs = Set(entries.compactMap { $0["id"] as? String })
            for annotation in old where !newIDs.contains(annotation.id) {
                map.removeAnnotation(annotation)
            }
            let oldByID = Dictionary(uniqueKeysWithValues: old.map { ($0.id, $0) })
            for entry in entries {
                guard let id = entry["id"] as? String,
                    let latitude = (entry["latitude"] as? NSNumber)?.doubleValue,
                    let longitude = (entry["longitude"] as? NSNumber)?.doubleValue,
                    CLLocationCoordinate2DIsValid(.init(latitude: latitude, longitude: longitude))
                else { continue }
                let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
                let title = entry["title"] as? String
                let subtitle = entry["subtitle"] as? String
                if let annotation = oldByID[id] {
                    annotation.coordinate = coordinate
                    annotation.title = title
                    annotation.subtitle = subtitle
                } else {
                    map.addAnnotation(BloomNativeMapAnnotationObject(
                        id: id, coordinate: coordinate, title: title, subtitle: subtitle))
                }
            }
        }

        private func updateOverlays(_ map: MKMapView) {
            let entries = node.props["overlays"] as? [[String: Any]] ?? []
            let newIDs = Set(entries.compactMap { $0["id"] as? String })
            let removedIDs = overlayEntries.keys.filter { !newIDs.contains($0) }
            for id in removedIDs {
                guard let old = overlayEntries.removeValue(forKey: id) else { continue }
                map.removeOverlay(old.overlay)
                overlayStyles.removeValue(forKey: ObjectIdentifier(old.overlay))
            }
            for entry in entries {
                guard let id = entry["id"] as? String else { continue }
                let signature = overlaySignature(entry)
                if let old = overlayEntries[id], old.signature == signature { continue }
                if let old = overlayEntries.removeValue(forKey: id) {
                    map.removeOverlay(old.overlay)
                    overlayStyles.removeValue(forKey: ObjectIdentifier(old.overlay))
                }
                guard let overlay = makeOverlay(entry) else {
                    emit("error", ["code": "invalid_overlay", "id": id,
                                   "message": "Map overlay coordinates or geometry are invalid."])
                    continue
                }
                let style = BloomMapOverlayStyle(
                    stroke: Self.color(entry["strokeColor"] as? String ?? "#007AFF"),
                    fill: Self.color(entry["fillColor"] as? String ?? entry["strokeColor"] as? String ?? "#007AFF")
                        .withAlphaComponent(CGFloat(min(max((entry["fillOpacity"] as? NSNumber)?.doubleValue ?? 0.2, 0), 1))),
                    lineWidth: CGFloat(max((entry["lineWidth"] as? NSNumber)?.doubleValue ?? 3, 0))
                )
                overlayEntries[id] = (signature, overlay)
                overlayStyles[ObjectIdentifier(overlay)] = style
                map.addOverlay(overlay, level: .aboveRoads)
            }
        }

        private func makeOverlay(_ entry: [String: Any]) -> MKOverlay? {
            let coordinates = (entry["points"] as? [[String: Any]] ?? []).compactMap { point -> CLLocationCoordinate2D? in
                guard let latitude = (point["latitude"] as? NSNumber)?.doubleValue,
                    let longitude = (point["longitude"] as? NSNumber)?.doubleValue
                else { return nil }
                let value = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
                return CLLocationCoordinate2DIsValid(value) ? value : nil
            }
            switch entry["kind"] as? String {
            case "polyline" where coordinates.count >= 2:
                return MKPolyline(coordinates: coordinates, count: coordinates.count)
            case "polygon" where coordinates.count >= 3:
                return MKPolygon(coordinates: coordinates, count: coordinates.count)
            case "circle" where coordinates.count == 1:
                let radius = (entry["radius"] as? NSNumber)?.doubleValue ?? 0
                return radius > 0 && radius.isFinite
                    ? MKCircle(center: coordinates[0], radius: radius) : nil
            default: return nil
            }
        }

        private func overlaySignature(_ entry: [String: Any]) -> String {
            guard let data = try? JSONSerialization.data(withJSONObject: entry, options: [.sortedKeys]),
                let value = String(data: data, encoding: .utf8)
            else { return "" }
            return value
        }

        private func updateControls(_ host: BloomMapHostView) {
            host.compass.isHidden = !node.bool("showsCompass", true)
            host.scale.isHidden = !node.bool("showsScale")
            host.zoomStack.isHidden = !node.bool("showsZoomControls")
            host.pitchButton.isHidden = !node.bool("showsPitchControl")
            let status = locationManager.authorizationStatus
            let authorized = status == .authorizedAlways || status == .authorizedWhenInUse
            host.userLocation.isHidden = !node.bool("showsUserLocation") || !authorized
            host.userLocation.isUserInteractionEnabled = authorized
        }

        private func updateLocation(_ map: MKMapView) {
            let requested = node.bool("requestsLocationAuthorization")
            if requested && !previousAuthorizationRequest && !didRequestAuthorization {
                didRequestAuthorization = true
                guard let purpose = Bundle.main.object(forInfoDictionaryKey: "NSLocationWhenInUseUsageDescription") as? String,
                    !purpose.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                else {
                    reportLocationError(
                        code: "missing_location_usage_description",
                        message: "Set NSLocationWhenInUseUsageDescription before requesting location authorization.")
                    publishAuthorization(locationManager.authorizationStatus)
                    previousAuthorizationRequest = requested
                    return
                }
                if locationManager.authorizationStatus == .notDetermined {
                    locationManager.requestWhenInUseAuthorization()
                }
            }
            previousAuthorizationRequest = requested
            let status = locationManager.authorizationStatus
            publishAuthorization(status)
            let allowed = status == .authorizedAlways || status == .authorizedWhenInUse
            map.showsUserLocation = node.bool("showsUserLocation") && allowed
            let tracking = node.string("userTrackingMode", "none")
            let trackingSignature = "\(tracking):\(allowed)"
            if trackingSignature != lastTrackingSignature {
                lastTrackingSignature = trackingSignature
                if allowed {
                    switch tracking {
                    case "follow": map.setUserTrackingMode(.follow, animated: true)
                    case "followWithHeading": map.setUserTrackingMode(.followWithHeading, animated: true)
                    default: map.setUserTrackingMode(.none, animated: false)
                    }
                }
            }
            if node.bool("showsUserLocation") && !allowed && status != .notDetermined {
                reportLocationError(
                    code: status == .denied ? "location_denied" : "location_restricted",
                    message: "MapKit user location is unavailable without location authorization.")
            } else if allowed || status == .notDetermined {
                lastLocationErrorSignature = nil
            }
        }

        private func reportLocationError(code: String, message: String) {
            guard lastLocationErrorSignature != code else { return }
            lastLocationErrorSignature = code
            emit("error", ["code": code, "message": message])
        }

        private func publishAuthorization(_ status: CLAuthorizationStatus) {
            let value: String
            switch status {
            case .notDetermined: value = "notDetermined"
            case .restricted: value = "restricted"
            case .denied: value = "denied"
            case .authorizedWhenInUse: value = "authorizedWhenInUse"
            case .authorizedAlways: value = "authorizedAlways"
            @unknown default: value = "unknown"
            }
            guard lastPublishedAuthorization != value else { return }
            lastPublishedAuthorization = value
            emit("locationAuthorization", value)
        }

        func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
            publishAuthorization(manager.authorizationStatus)
            if let host {
                updateLocation(host.mapView)
                updateControls(host)
            }
        }

        func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
            publishAuthorization(status)
            if let host {
                updateLocation(host.mapView)
                updateControls(host)
            }
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            let region = mapView.region
            // Record the live region before sending it to Dart so the next
            // controlled-value echo is recognized as current native state.
            lastRegion = region
            emit("region", ["latitude": region.center.latitude,
                            "longitude": region.center.longitude,
                            "latitudeDelta": region.span.latitudeDelta,
                            "longitudeDelta": region.span.longitudeDelta])
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let annotation = view.annotation as? BloomNativeMapAnnotationObject else { return }
            emit("select", annotation.id)
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            let style = overlayStyles[ObjectIdentifier(overlay)] ?? BloomMapOverlayStyle.default
            if let line = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: line)
                renderer.strokeColor = style.stroke
                renderer.lineWidth = style.lineWidth
                return renderer
            }
            if let polygon = overlay as? MKPolygon {
                let renderer = MKPolygonRenderer(polygon: polygon)
                renderer.strokeColor = style.stroke
                renderer.fillColor = style.fill
                renderer.lineWidth = style.lineWidth
                return renderer
            }
            if let circle = overlay as? MKCircle {
                let renderer = MKCircleRenderer(circle: circle)
                renderer.strokeColor = style.stroke
                renderer.fillColor = style.fill
                renderer.lineWidth = style.lineWidth
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let point = annotation as? BloomNativeMapAnnotationObject else { return nil }
            let id = "BloomNativeMapPin"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView
                ?? MKMarkerAnnotationView(annotation: point, reuseIdentifier: id)
            view.annotation = point
            view.canShowCallout = point.title != nil || point.subtitle != nil
            return view
        }

        private func emit(_ name: String, _ value: Any) { _ = node.emit(model, name, value) }

        func stop() {
            locationManager.delegate = nil
            locationManager.stopUpdatingLocation()
        }

        private static func color(_ raw: String) -> UIColor {
            let value = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
            guard let hex = UInt64(value, radix: 16) else { return .systemBlue }
            if value.count == 8 {
                return UIColor(red: CGFloat((hex >> 16) & 0xff) / 255,
                               green: CGFloat((hex >> 8) & 0xff) / 255,
                               blue: CGFloat(hex & 0xff) / 255,
                               alpha: CGFloat((hex >> 24) & 0xff) / 255)
            }
            return UIColor(red: CGFloat((hex >> 16) & 0xff) / 255,
                           green: CGFloat((hex >> 8) & 0xff) / 255,
                           blue: CGFloat(hex & 0xff) / 255,
                           alpha: 1)
        }
    }
}

private final class BloomMapHostView: UIView {
    let mapView = MKMapView()
    let compass: MKCompassButton
    let scale: MKScaleView
    let userLocation: MKUserTrackingButton
    let zoomStack = UIStackView()
    let pitchButton = UIButton(type: .system)
    private let controls = UIStackView()

    override init(frame: CGRect) {
        compass = MKCompassButton(mapView: mapView)
        scale = MKScaleView(mapView: mapView)
        userLocation = MKUserTrackingButton(mapView: mapView)
        super.init(frame: frame)
        backgroundColor = .clear
        mapView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(mapView)
        NSLayoutConstraint.activate([
            mapView.leadingAnchor.constraint(equalTo: leadingAnchor),
            mapView.trailingAnchor.constraint(equalTo: trailingAnchor),
            mapView.topAnchor.constraint(equalTo: topAnchor),
            mapView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        compass.compassVisibility = .visible
        scale.scaleVisibility = .visible
        zoomStack.axis = .vertical
        zoomStack.spacing = 6
        zoomStack.addArrangedSubview(zoomButton(systemName: "plus", selector: #selector(zoomIn)))
        zoomStack.addArrangedSubview(zoomButton(systemName: "minus", selector: #selector(zoomOut)))
        controls.axis = .vertical
        controls.alignment = .trailing
        controls.spacing = 8
        controls.translatesAutoresizingMaskIntoConstraints = false
        controls.addArrangedSubview(compass)
        pitchButton.setTitle("3D", for: .normal)
        pitchButton.backgroundColor = .secondarySystemBackground
        pitchButton.tintColor = .label
        pitchButton.layer.cornerRadius = 6
        pitchButton.addTarget(self, action: #selector(togglePitch), for: .touchUpInside)
        controls.addArrangedSubview(pitchButton)
        controls.addArrangedSubview(userLocation)
        controls.addArrangedSubview(scale)
        controls.addArrangedSubview(zoomStack)
        addSubview(controls)
        NSLayoutConstraint.activate([
            controls.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -12),
            controls.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 12),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func zoomButton(systemName: String, selector: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: systemName), for: .normal)
        button.backgroundColor = .secondarySystemBackground
        button.tintColor = .label
        button.layer.cornerRadius = 6
        button.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 36),
            button.heightAnchor.constraint(equalToConstant: 36),
        ])
        button.addTarget(self, action: selector, for: .touchUpInside)
        return button
    }

    @objc private func zoomIn() { zoom(by: 0.5) }
    @objc private func zoomOut() { zoom(by: 2) }
    @objc private func togglePitch() {
        let camera = mapView.camera.copy() as! MKMapCamera
        camera.pitch = camera.pitch > 0 ? 0 : 45
        mapView.setCamera(camera, animated: true)
    }
    private func zoom(by multiplier: Double) {
        let camera = mapView.camera.copy() as! MKMapCamera
        camera.altitude = min(max(camera.altitude * multiplier, 100), 100_000_000)
        mapView.setCamera(camera, animated: true)
    }
}

private final class BloomNativeMapAnnotationObject: NSObject, MKAnnotation {
    let id: String
    dynamic var coordinate: CLLocationCoordinate2D
    dynamic var title: String?
    dynamic var subtitle: String?
    init(id: String, coordinate: CLLocationCoordinate2D, title: String?, subtitle: String?) {
        self.id = id
        self.coordinate = coordinate
        self.title = title
        self.subtitle = subtitle
    }
}

private struct BloomMapOverlayStyle {
    static let `default` = BloomMapOverlayStyle(stroke: .systemBlue, fill: UIColor.systemBlue.withAlphaComponent(0.2), lineWidth: 3)
    let stroke: UIColor
    let fill: UIColor
    let lineWidth: CGFloat
}

private struct BloomNativeLookAround: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        controller.view.backgroundColor = .secondarySystemBackground
        context.coordinator.load(node: node, model: model, host: controller)
        return controller
    }

    func updateUIViewController(_ controller: UIViewController, context: Context) {
        context.coordinator.load(node: node, model: model, host: controller)
    }

    static func dismantleUIViewController(_ controller: UIViewController, coordinator: Coordinator) {
        coordinator.cancel()
        coordinator.removeChild(from: controller)
    }

    @MainActor
    final class Coordinator {
        var node: BloomTreeNode
        var model: BloomPropsModel
        private weak var host: UIViewController?
        private var request: AnyObject?
        private var child: UIViewController?
        private var coordinateKey: String?

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }

        func load(node: BloomTreeNode, model: BloomPropsModel, host: UIViewController) {
            self.node = node
            self.model = model
            self.host = host
            let lat = node.number("latitude")
            let lon = node.number("longitude")
            let key = "\(lat):\(lon)"
            guard key != coordinateKey else {
                configureChild()
                return
            }
            coordinateKey = key
            cancel()
            removeChild(from: host)
            guard #available(iOS 16.0, *) else {
                emit("error", ["code": "unsupported_os", "message": "Look Around requires iOS 16 or later."])
                return
            }
            let request = MKLookAroundSceneRequest(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon))
            self.request = request
            emit("loading", true)
            request.getSceneWithCompletionHandler { [weak self, weak host, weak request] scene, error in
                DispatchQueue.main.async {
                    guard let self, let host, self.request === request else { return }
                    self.request = nil
                    self.emit("loading", false)
                    guard let scene else {
                        self.emit("error", ["code": "look_around_unavailable",
                                            "message": error?.localizedDescription ?? "No Look Around imagery is available at this coordinate."])
                        return
                    }
                    let controller = MKLookAroundViewController(scene: scene)
                    self.child = controller
                    host.addChild(controller)
                    controller.view.translatesAutoresizingMaskIntoConstraints = false
                    host.view.addSubview(controller.view)
                    NSLayoutConstraint.activate([
                        controller.view.leadingAnchor.constraint(equalTo: host.view.leadingAnchor),
                        controller.view.trailingAnchor.constraint(equalTo: host.view.trailingAnchor),
                        controller.view.topAnchor.constraint(equalTo: host.view.topAnchor),
                        controller.view.bottomAnchor.constraint(equalTo: host.view.bottomAnchor),
                    ])
                    controller.didMove(toParent: host)
                    self.configureChild()
                }
            }
        }

        private func configureChild() {
            guard #available(iOS 16.0, *), let child = child as? MKLookAroundViewController else { return }
            child.isNavigationEnabled = node.bool("allowsNavigation", true)
            child.showsRoadLabels = node.bool("showsRoadLabels", true)
        }

        func cancel() {
            if #available(iOS 16.0, *) {
                (request as? MKLookAroundSceneRequest)?.cancel()
            }
            request = nil
        }

        func removeChild(from host: UIViewController) {
            guard let child else { return }
            child.willMove(toParent: nil)
            child.view.removeFromSuperview()
            child.removeFromParent()
            self.child = nil
        }

        private func emit(_ event: String, _ value: Any) { _ = node.emit(model, event, value) }
    }
}
