import Foundation
import MapKit
import EventKit
import FirebaseAuth
import FirebaseFirestore

struct EchoConcert {
    let id: String
    let name: String
    let venue: String
    let date: Date
    let coordinate: CLLocationCoordinate2D
}

struct EchoBuddy {
    let uid: String
    let username: String
    let miles: Double
}

enum EchoService {
    static let ticketmasterKey = "yfpNwvRaXQjwMnT73PZJikNhQUx5NupE"

    static let db = Firestore.firestore()
    static let eventStore = EKEventStore()
    static var uid: String { Auth.auth().currentUser?.uid ?? "" }
    static var username: String { Auth.auth().currentUser?.displayName ?? "user" }

    static var radiusMiles: Int {
        get { let r = UserDefaults.standard.integer(forKey: "echoRadiusMiles"); return r == 0 ? 25 : r }
        set { UserDefaults.standard.set(newValue, forKey: "echoRadiusMiles") }
    }

    static func fetchConcerts(near loc: CLLocation, completion: @escaping ([EchoConcert]) -> Void) {
        let c = loc.coordinate
        let url = URL(string: "https://app.ticketmaster.com/discovery/v2/events.json?apikey=\(ticketmasterKey)&classificationName=music&sort=date,asc&size=100&unit=miles&radius=\(radiusMiles)&latlong=\(c.latitude),\(c.longitude)")!

        URLSession.shared.dataTask(with: url) { data, _, _ in
            let json = (try? JSONSerialization.jsonObject(with: data ?? Data())) as? [String: Any]
            let events = (json?["_embedded"] as? [String: Any])?["events"] as? [[String: Any]] ?? []

            let concerts = events.compactMap { e -> EchoConcert? in
                guard let id = e["id"] as? String,
                      let name = e["name"] as? String,
                      let venue = ((e["_embedded"] as? [String: Any])?["venues"] as? [[String: Any]])?.first,
                      let spot = venue["location"] as? [String: String],
                      let lat = Double(spot["latitude"] ?? ""),
                      let lng = Double(spot["longitude"] ?? "") else { return nil }
                let start = (e["dates"] as? [String: Any])?["start"] as? [String: Any]
                let date = (start?["dateTime"] as? String).flatMap { ISO8601DateFormatter().date(from: $0) } ?? Date()
                return EchoConcert(id: id, name: name, venue: venue["name"] as? String ?? "Venue TBA",
                                   date: date, coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lng))
            }
            DispatchQueue.main.async { completion(concerts) }
        }.resume()
    }

    static func isOptedIn(completion: @escaping (Bool) -> Void) {
        db.collection("users").document(uid).getDocument { snap, _ in
            completion(snap?.data()?["echoOptIn"] as? Bool ?? false)
        }
    }

    static func setOptIn(_ isOn: Bool) {
        db.collection("users").document(uid).setData(["echoOptIn": isOn], merge: true)
        db.collection("echoAttendees").whereField("uid", isEqualTo: uid).getDocuments { snap, _ in
            snap?.documents.forEach { $0.reference.updateData(["lookingForBuddy": isOn]) }
        }
    }

    static func markGoing(_ concert: EchoConcert, from loc: CLLocation, completion: @escaping () -> Void = {}) {
        isOptedIn { optedIn in
            db.collection("echoAttendees").document("\(concert.id)_\(uid)").setData([
                "concertId": concert.id,
                "concertName": concert.name,
                "date": Timestamp(date: concert.date),
                "uid": uid,
                "username": username,
                "lookingForBuddy": optedIn,
                "location": GeoPoint(latitude: (loc.coordinate.latitude * 100).rounded() / 100,
                                     longitude: (loc.coordinate.longitude * 100).rounded() / 100)
            ], merge: true) { _ in completion() }
        }
    }

    static func addToCalendar(_ concert: EchoConcert, completion: @escaping (Bool) -> Void) {
        eventStore.requestWriteOnlyAccessToEvents { granted, _ in
            var saved = false
            if granted {
                let event = EKEvent(eventStore: eventStore)
                event.title = "🎵 \(concert.name)"
                event.location = concert.venue
                event.startDate = concert.date
                event.endDate = concert.date.addingTimeInterval(3 * 3600)
                event.calendar = eventStore.defaultCalendarForNewEvents
                saved = (try? eventStore.save(event, span: .thisEvent)) != nil
            }
            DispatchQueue.main.async { completion(saved) }
        }
    }

    static func fetchBuddies(for concert: EchoConcert, near loc: CLLocation, completion: @escaping ([EchoBuddy]) -> Void) {
        db.collection("echoLikes")
            .whereField("from", isEqualTo: uid)
            .whereField("concertId", isEqualTo: concert.id)
            .getDocuments { swipedSnap, _ in
                let alreadySwiped = Set(swipedSnap?.documents.compactMap { $0.data()["to"] as? String } ?? [])

                db.collection("echoAttendees")
                    .whereField("concertId", isEqualTo: concert.id)
                    .whereField("lookingForBuddy", isEqualTo: true)
                    .getDocuments { snap, _ in
                        let me = MKMapPoint(loc.coordinate)
                        let buddies = (snap?.documents ?? []).compactMap { doc -> EchoBuddy? in
                            let d = doc.data()
                            guard let them = d["uid"] as? String, them != uid, !alreadySwiped.contains(them),
                                  let g = d["location"] as? GeoPoint else { return nil }
                            let miles = MKMapPoint(CLLocationCoordinate2D(latitude: g.latitude, longitude: g.longitude))
                                .distance(to: me) / 1609.344
                            guard miles <= Double(radiusMiles) else { return nil }
                            return EchoBuddy(uid: them, username: d["username"] as? String ?? "user", miles: miles)
                        }
                        completion(buddies.sorted { $0.miles < $1.miles })
                    }
            }
    }

    static func swipe(_ buddy: EchoBuddy, liked: Bool, concert: EchoConcert, completion: @escaping (Bool) -> Void) {
        let likes = db.collection("echoLikes")
        likes.document("\(concert.id)_\(uid)_\(buddy.uid)").setData([
            "concertId": concert.id, "from": uid, "to": buddy.uid, "liked": liked
        ]) { _ in
            guard liked else { return completion(false) }

            // Check their like only after ours is saved, so two people liking at the same time still match
            likes.document("\(concert.id)_\(buddy.uid)_\(uid)").getDocument { snap, _ in
                let isMatch = snap?.data()?["liked"] as? Bool ?? false
                if isMatch {
                    let pair = [uid, buddy.uid].sorted()
                    db.collection("echoMatches").document("\(concert.id)_\(pair[0])_\(pair[1])").setData([
                        "concertId": concert.id,
                        "concertName": concert.name,
                        "users": pair,
                        // Both usernames, so the Matches list can show who you matched with
                        "names": [uid: username, buddy.uid: buddy.username],
                        "createdAt": FieldValue.serverTimestamp()
                    ])
                }
                completion(isMatch)
            }
        }
    }
}
