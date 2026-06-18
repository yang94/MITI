import AppKit
import SwiftUI
import MapKit
import CoreLocation

// MARK: - Address Map View (NSViewRepresentable)

struct AddressMapView: NSViewRepresentable {
    let address: String
    let coordinate: CLLocationCoordinate2D
    let placemark: CLPlacemark

    func makeNSView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.isZoomEnabled = true
        mapView.isScrollEnabled = true
        mapView.isRotateEnabled = false
        mapView.showsZoomControls = true
        mapView.showsCompass = false
        mapView.autoresizingMask = [.width, .height]

        let annotation = MKPointAnnotation()
        annotation.coordinate = coordinate
        annotation.title = placemark.name ?? address
        if let subLocality = placemark.subLocality {
            annotation.subtitle = subLocality
        }
        mapView.addAnnotation(annotation)

        let region = MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
        )
        mapView.setRegion(region, animated: false)

        return mapView
    }

    func updateNSView(_ mapView: MKMapView, context: Context) {
        mapView.removeAnnotations(mapView.annotations)
        let annotation = MKPointAnnotation()
        annotation.coordinate = coordinate
        annotation.title = placemark.name ?? address
        if let subLocality = placemark.subLocality {
            annotation.subtitle = subLocality
        }
        mapView.addAnnotation(annotation)

        let region = MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
        )
        mapView.setRegion(region, animated: true)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    class Coordinator: NSObject, MKMapViewDelegate {
        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            let identifier = "AddressPin"
            var view = mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKMarkerAnnotationView
            if view == nil {
                view = MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: identifier)
                view?.canShowCallout = true
                view?.markerTintColor = NSColor(calibratedRed: 0.2, green: 0.65, blue: 0.95, alpha: 1)
            } else {
                view?.annotation = annotation
            }
            return view
        }
    }
}

// MARK: - CLPlacemark Extension

extension CLPlacemark {
    var compactAddress: String {
        var parts: [String] = []
        if let country = country { parts.append(country) }
        if let administrativeArea = administrativeArea { parts.append(administrativeArea) }
        if let locality = locality { parts.append(locality) }
        if let subLocality = subLocality { parts.append(subLocality) }
        if let thoroughfare = thoroughfare { parts.append(thoroughfare) }
        return parts.joined(separator: " · ")
    }
}
