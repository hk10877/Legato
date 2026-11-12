import UIKit
import MapKit

// A map pin that holds every concert playing at one venue
class EchoVenuePin: MKPointAnnotation {
    var concerts: [EchoConcert] = []
}

// Echo map screen. The layout is in Echo.storyboard, so this file only has the logic.
// The chat bubble button opens Matches with a segue in the storyboard.
class EchoViewController: UIViewController, CLLocationManagerDelegate, MKMapViewDelegate {

    // Connected to views in Echo.storyboard
    @IBOutlet weak var mapView: MKMapView!
    @IBOutlet weak var radiusControl: UISegmentedControl!
    @IBOutlet weak var introStackView: UIStackView!

    let locManager = CLLocationManager()
    let radiusOptions = [10, 25, 50, 100]
    var here: CLLocation?
    // Austin, used only if the real location can't be found
    let fallbackLocation = CLLocation(latitude: 30.2672, longitude: -97.7431)

    override func viewDidLoad() {
        super.viewDidLoad()
        // Start on the saved radius and make the selected text white
        radiusControl.selectedSegmentIndex = radiusOptions.firstIndex(of: EchoService.radiusMiles) ?? 1
        radiusControl.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
        locManager.delegate = self
        locationManagerDidChangeAuthorization(locManager)
    }

    // "Allow While Using App" button: ask for location, or open Settings if we already asked
    @IBAction func allowTapped(_ sender: Any) {
        if locManager.authorizationStatus == .notDetermined {
            locManager.requestWhenInUseAuthorization()
        } else if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // "Not Now" button: go back to the Home tab
    @IBAction func notNowTapped(_ sender: Any) {
        tabBarController?.selectedIndex = 0
    }

    // The radius picker changed, so search for concerts again
    @IBAction func radiusChanged(_ sender: Any) {
        EchoService.radiusMiles = radiusOptions[radiusControl.selectedSegmentIndex]
        loadConcerts()
    }

    func loadConcerts() {
        guard let here = here else { return }
        let meters = Double(EchoService.radiusMiles) * 1609.344 * 2
        mapView.setRegion(MKCoordinateRegion(center: here.coordinate, latitudinalMeters: meters, longitudinalMeters: meters), animated: true)

        EchoService.fetchConcerts(near: here) { concerts in
            self.mapView.removeAnnotations(self.mapView.annotations.filter { $0 is EchoVenuePin })
            for group in Dictionary(grouping: concerts, by: { $0.venue }).values {
                let pin = EchoVenuePin()
                pin.concerts = group
                pin.coordinate = group[0].coordinate
                pin.title = group[0].venue
                self.mapView.addAnnotation(pin)
            }
            if concerts.isEmpty {
                self.echoAlert("No concerts found", "Nothing within \(EchoService.radiusMiles) miles. Try a bigger radius.")
            }
        }
    }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        let allowed = m.authorizationStatus == .authorizedWhenInUse || m.authorizationStatus == .authorizedAlways
        introStackView.isHidden = allowed
        mapView.isHidden = !allowed
        radiusControl.isHidden = !allowed
        // Concerts load once the real location arrives, so an old search can't replace a newer one
        if allowed { m.requestLocation() }
    }

    func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        here = locs.last
        loadConcerts()
    }

    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        print("Location error:", error)
        if here == nil {
            here = fallbackLocation
            loadConcerts()
        }
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        guard let pin = annotation as? EchoVenuePin else { return nil }
        let marker = MKMarkerAnnotationView(annotation: pin, reuseIdentifier: nil)
        marker.markerTintColor = UIColor(named: "LegatoBlue")
        marker.glyphImage = UIImage(systemName: "music.note")
        marker.displayPriority = .required
        return marker
    }

    func mapView(_ mapView: MKMapView, didSelect annotation: MKAnnotation) {
        guard let pin = annotation as? EchoVenuePin else { return }
        mapView.deselectAnnotation(pin, animated: true)
        if pin.concerts.count == 1 { return showConcert(pin.concerts[0]) }

        let sheet = UIAlertController(title: pin.title, message: "Pick a show", preferredStyle: .actionSheet)
        for c in pin.concerts.prefix(10) {
            sheet.addAction(UIAlertAction(title: "\(c.name) · \(c.date.formatted(date: .abbreviated, time: .omitted))", style: .default) { _ in
                self.showConcert(c)
            })
        }
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(sheet, animated: true)
    }

    func showConcert(_ c: EchoConcert) {
        let sheet = UIAlertController(title: c.name,
                                      message: "\(c.date.formatted(date: .complete, time: .shortened))\n\(c.venue)",
                                      preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "Add to Calendar", style: .default) { _ in self.addToCalendar(c) })
        sheet.addAction(UIAlertAction(title: "Find a Buddy", style: .default) { _ in self.findBuddy(c) })
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(sheet, animated: true)
    }

    // Firestore crashes on an empty user ID, so stop here if nobody is logged in
    func isLoggedIn() -> Bool {
        if EchoService.uid.isEmpty {
            echoAlert("Not logged in", "Please log in again to use Echo.")
            return false
        }
        return true
    }

    func addToCalendar(_ c: EchoConcert) {
        guard let here = here, isLoggedIn() else { return }
        EchoService.markGoing(c, from: here)
        EchoService.addToCalendar(c) { saved in
            if saved {
                self.echoAlert("Added to Calendar 🎉", "You're going! Tap Find a Buddy to meet others going too.")
            } else {
                self.echoAlert("Calendar access needed", "Allow Calendar access for Legato in Settings.")
            }
        }
    }

    func findBuddy(_ c: EchoConcert) {
        guard let here = here, isLoggedIn() else { return }
        let ask = UIAlertController(title: "Find a concert buddy?",
                                    message: "Others going to \(c.name) will be able to see you too.",
                                    preferredStyle: .alert)
        ask.addAction(UIAlertAction(title: "Not Now", style: .cancel))
        ask.addAction(UIAlertAction(title: "Let's Go", style: .default) { _ in
            EchoService.setOptIn(true)
            EchoService.markGoing(c, from: here)
            // Open Find a Buddy (segue "showBuddy" in Echo.storyboard)
            self.performSegue(withIdentifier: "showBuddy", sender: c)
        })
        present(ask, animated: true)
    }

    // Hands the concert and location to the Find a Buddy screen
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showBuddy",
           let buddyScreen = segue.destination as? BuddySwipeViewController,
           let concert = sender as? EchoConcert {
            buddyScreen.concert = concert
            buddyScreen.location = here ?? fallbackLocation
        }
    }
}

extension UIViewController {
    func echoAlert(_ title: String, _ message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
