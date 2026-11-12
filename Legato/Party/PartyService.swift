//
//  PartyService.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

// Reads and saves Listening Party data online
final class PartyService {
    // The one shared copy used by every screen
    static let shared = PartyService()
    // Private so no other copy can be made
    private init() {}

    private let db = Firestore.firestore()
    private var parties: CollectionReference { db.collection("parties") }

    // Who is logged in
    var currentUid: String? { Auth.auth().currentUser?.uid }
    var currentName: String { Auth.auth().currentUser?.displayName ?? "listener" }

    // Keeps the list of parties that haven't ended up to date
    func listenToActiveParties(onChange: @escaping ([ListeningParty]) -> Void) -> ListenerRegistration {
        parties
            .whereField("endsAt", isGreaterThan: Timestamp(date: Date()))
            .order(by: "endsAt")
            .addSnapshotListener { snapshot, error in
                if let error = error { print("Party list error: \(error.localizedDescription)") }
                let list = snapshot?.documents.compactMap { ListeningParty(document: $0) } ?? []
                onChange(list.sorted { $0.startAt < $1.startAt })
            }
    }

    // Keeps the list of parties you host up to date
    func listenToMyParties(onChange: @escaping ([ListeningParty]) -> Void) -> ListenerRegistration? {
        guard let uid = currentUid else { return nil }
        return parties
            .whereField("hostUid", isEqualTo: uid)
            .addSnapshotListener { snapshot, error in
                if let error = error { print("My parties error: \(error.localizedDescription)") }
                let list = snapshot?.documents.compactMap { ListeningParty(document: $0) } ?? []
                onChange(list.sorted { $0.startAt > $1.startAt })
            }
    }

    // Keeps one party up to date
    func listenToParty(id: String, onChange: @escaping (ListeningParty?) -> Void) -> ListenerRegistration {
        parties.document(id).addSnapshotListener { snapshot, _ in
            onChange(snapshot.flatMap { ListeningParty(document: $0) })
        }
    }

    // Gets the people you follow
    func fetchFollowing(completion: @escaping (Set<String>) -> Void) {
        guard let uid = currentUid else { completion([]); return }
        db.collection("users").document(uid).getDocument { snapshot, _ in
            let ids = snapshot?.data()?["following"] as? [String] ?? []
            completion(Set(ids))
        }
    }

    // Saves your user ID so others can see it
    func saveMyProfile() {
        guard let uid = currentUid else { return }
        db.collection("users").document(uid).setData(["userID": currentName], merge: true)
    }

    // Gets the user IDs of people you follow (up to 30)
    func fetchUserIDs(for uids: Set<String>, completion: @escaping ([String]) -> Void) {
        let ids = Array(uids.prefix(30))
        guard !ids.isEmpty else { completion([]); return }
        db.collection("users").whereField(FieldPath.documentID(), in: ids).getDocuments { snapshot, _ in
            let names = snapshot?.documents.compactMap { $0.data()["userID"] as? String } ?? []
            completion(names.sorted())
        }
    }

    // Saves a new party and gives back its ID
    func createParty(name: String,
                     description: String,
                     vibes: [String],
                     album: AlbumResult,
                     tracks: [PartyTrack],
                     startAt: Date,
                     visibility: PartyVisibility,
                     completion: @escaping (Result<String, Error>) -> Void) {
        guard let uid = currentUid else { completion(.failure(PartyError.notSignedIn)); return }

        let totalMs = tracks.reduce(0) { $0 + $1.durationMs }
        let playback = PlaybackState(isPlaying: true, trackIndex: 0, positionMs: 0, updatedAt: startAt)

        let ref = parties.document()
        let data: [String: Any] = [
            "name": name,
            "description": description,
            "vibes": vibes,
            "hostUid": uid,
            "hostName": currentName,
            "albumTitle": album.title,
            "albumArtist": album.artist,
            "artworkURL": album.artworkURL?.absoluteString ?? "",
            "releaseDate": Timestamp(date: album.releaseDate),
            "tracks": tracks.map { $0.dictionary },
            "startAt": Timestamp(date: startAt),
            "endsAt": Timestamp(date: startAt.addingTimeInterval(Double(totalMs) / 1000)),
            "visibility": visibility.rawValue,
            "playback": playback.dictionary,
            "createdAt": FieldValue.serverTimestamp()
        ]
        ref.setData(data) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(ref.documentID))
            }
        }
    }

    // Saves play, pause or skip for everyone
    func updatePlayback(partyID: String, isPlaying: Bool, trackIndex: Int, positionMs: Int, endsAt: Date) {
        let playback: [String: Any] = [
            "isPlaying": isPlaying,
            "trackIndex": trackIndex,
            "positionMs": positionMs,
            "updatedAt": FieldValue.serverTimestamp()
        ]
        parties.document(partyID).updateData([
            "playback": playback,
            "endsAt": Timestamp(date: endsAt)
        ])
    }

    // Ends the party for everyone
    func endParty(partyID: String, trackCount: Int) {
        updatePlayback(partyID: partyID, isPlaying: false, trackIndex: trackCount, positionMs: 0, endsAt: Date())
    }

    // Adds you to the party's listeners
    func join(partyID: String) {
        guard let uid = currentUid else { return }
        parties.document(partyID).collection("listeners").document(uid)
            .setData(["name": currentName, "joinedAt": FieldValue.serverTimestamp()])
    }

    // Removes you from the party's listeners
    func leave(partyID: String) {
        guard let uid = currentUid else { return }
        parties.document(partyID).collection("listeners").document(uid).delete()
    }

    // Keeps the number of listeners up to date
    func listenToListenerCount(partyID: String, onChange: @escaping (Int) -> Void) -> ListenerRegistration {
        parties.document(partyID).collection("listeners").addSnapshotListener { snapshot, _ in
            onChange(snapshot?.count ?? 0)
        }
    }

    // Gets the last 100 messages and updates when a new one comes in
    func listenToMessages(partyID: String, onChange: @escaping ([PartyMessage]) -> Void) -> ListenerRegistration {
        parties.document(partyID).collection("messages")
            .order(by: "createdAt")
            .limit(toLast: 100)
            .addSnapshotListener { snapshot, _ in
                onChange(snapshot?.documents.compactMap { PartyMessage(document: $0) } ?? [])
            }
    }

    // Saves one chat message
    func sendMessage(partyID: String, text: String) {
        guard let uid = currentUid else { return }
        parties.document(partyID).collection("messages").addDocument(data: [
            "uid": uid,
            "name": currentName,
            "text": text,
            "createdAt": FieldValue.serverTimestamp()
        ])
    }
}

