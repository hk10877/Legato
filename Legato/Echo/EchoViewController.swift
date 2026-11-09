import UIKit
import MapKit

class EchoVenuePin: MKPointAnnotation {
    var concerts: [EchoConcert] = []
}

class EchoViewController: UIViewController, CLLocationManagerDelegate, MKMapViewDelegate {

    let locManager = CLLocationManager()
    let mapView = MKMapView()
    let introView = UIStackView()
    let radiusPicker = UISegmentedControl(items: ["10 mi", "25 mi", "50 mi", "100 mi"])
    let radiusOptions = [10, 25, 50, 100]
    var here: CLLocation?
    // Austin, used only if the real location can't be found
    let fallbackLocation = CLLocation(latitude: 30.2672, longitude: -97.7431)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(named: "LegatoCream")
        // No title, so the map fills the whole screen
        navigationItem.title = nil
        navigationItem.largeTitleDisplayMode = .never
        buildMap()
        buildIntro()
        locManager.delegate = self
        locationManagerDidChangeAuthorization(locManager)
        // Chat bubble button that opens your Echo matches
        navigationItem.rightBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "bubble.left.and.bubble.right"),
                                                            primaryAction: UIAction { _ in self.showMatches() })
    }

    func showMatches() {
        let storyboard = UIStoryboard(name: "EchoChat", bundle: nil)
        let matches = storyboard.instantiateViewController(withIdentifier: "EchoMatchesViewController")
        navigationController?.pushViewController(matches, animated: true)
    }

    func buildIntro() {
        let globe = UIImageView(image: UIImage(systemName: "globe.americas.fill"))
        globe.tintColor = UIColor(named: "LegatoBlue")
        globe.contentMode = .scaleAspectFit
        globe.heightAnchor.constraint(equalToConstant: 160).isActive = true

        let title = UILabel()
        title.text = "Find shows near you"
        title.font = .boldSystemFont(ofSize: 28)
        title.textColor = UIColor(named: "LegatoInk")
        title.textAlignment = .center

        let body = UILabel()
        body.text = "We use your location to show concerts and buddies nearby."
        body.textColor = UIColor(named: "LegatoMuted")
        body.textAlignment = .center
        body.numberOfLines = 0

        let allow = echoButton("Allow While Using App", filled: true) {
            if self.locManager.authorizationStatus == .notDetermined {
                self.locManager.requestWhenInUseAuthorization()
            } else {
                UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
            }
        }
        let notNow = echoButton("Not Now", filled: false) {
            self.tabBarController?.selectedIndex = 0
        }

        [globe, title, body, allow, notNow].forEach { introView.addArrangedSubview($0) }
        introView.axis = .vertical
        introView.spacing = 16
        introView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(introView)
        NSLayoutConstraint.activate([
            introView.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            introView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            introView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32)
        ])
    }

    func buildMap() {
        mapView.delegate = self
        mapView.showsUserLocation = true
        mapView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mapView)
        NSLayoutConstraint.activate([
            mapView.topAnchor.constraint(equalTo: view.topAnchor),
            mapView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mapView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mapView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        radiusPicker.selectedSegmentIndex = radiusOptions.firstIndex(of: EchoService.radiusMiles) ?? 1
        radiusPicker.backgroundColor = .systemBackground
        radiusPicker.selectedSegmentTintColor = UIColor(named: "LegatoBlue")
        radiusPicker.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
        radiusPicker.addTarget(self, action: #selector(radiusChanged), for: .valueChanged)
        radiusPicker.translatesAutoresizingMaskIntoConstraints = false
        mapView.addSubview(radiusPicker)
        NSLayoutConstraint.activate([
            radiusPicker.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            radiusPicker.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            radiusPicker.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20)
        ])
    }

    @objc func radiusChanged() {
        EchoService.radiusMiles = radiusOptions[radiusPicker.selectedSegmentIndex]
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
        introView.isHidden = allowed
        mapView.isHidden = !allowed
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
            self.navigationController?.pushViewController(BuddySwipeViewController(concert: c, location: here), animated: true)
        })
        present(ask, animated: true)
    }
}

func echoButton(_ title: String, filled: Bool, action: @escaping () -> Void) -> UIButton {
    var config: UIButton.Configuration = filled ? .filled() : .plain()
    config.title = title
    config.cornerStyle = .capsule
    config.baseBackgroundColor = UIColor(named: "LegatoBlue")
    config.baseForegroundColor = filled ? .white : UIColor(named: "LegatoBlue")
    if !filled {
        config.background.strokeColor = UIColor(named: "LegatoBlue")
        config.background.strokeWidth = 2
    }
    let button = UIButton(configuration: config, primaryAction: UIAction { _ in action() })
    button.heightAnchor.constraint(equalToConstant: 52).isActive = true
    return button
}

extension UIViewController {
    func echoAlert(_ title: String, _ message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
