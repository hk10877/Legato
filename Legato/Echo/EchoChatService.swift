//
//  EchoChatService.swift
//  Legato
//

import FirebaseFirestore

// Loads your matches and sends and gets chat messages
class EchoChatService {

    // Makes the chat ID from the concert and both user IDs
    static func matchID(concertId: String, buddyUid: String) -> String {
        let pair = [EchoService.uid, buddyUid].sorted()
        return "\(concertId)_\(pair[0])_\(pair[1])"
    }

    // Gets all your matches, newest first
    static func fetchMatches(completion: @escaping ([EchoMatch]) -> Void) {
        let myUid = EchoService.uid
        EchoService.db.collection("echoMatches")
            .whereField("users", arrayContains: myUid)
            .getDocuments { snapshot, error in
                if let error = error {
                    print("Echo matches error:", error)
                }
                var matches: [EchoMatch] = []
                for document in snapshot?.documents ?? [] {
                    let data = document.data()
                    let users = data["users"] as? [String] ?? []
                    let names = data["names"] as? [String: String] ?? [:]
                    let buddyUid = users.first { $0 != myUid } ?? ""
                    let createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
                    let match = EchoMatch(id: document.documentID,
                                          concertName: data["concertName"] as? String ?? "Concert",
                                          buddyName: names[buddyUid] ?? "buddy",
                                          createdAt: createdAt)
                    matches.append(match)
                }
                matches.sort { $0.createdAt > $1.createdAt }
                completion(matches)
            }
    }

    // Gets the last 100 messages and updates when a new one comes in
    static func listenToMessages(matchID: String, onChange: @escaping ([EchoMessage]) -> Void) -> ListenerRegistration {
        return EchoService.db.collection("echoMatches").document(matchID).collection("messages")
            .order(by: "createdAt")
            .limit(toLast: 100)
            .addSnapshotListener { snapshot, error in
                if let error = error {
                    print("Echo chat error:", error)
                }
                var messages: [EchoMessage] = []
                for document in snapshot?.documents ?? [] {
                    let data = document.data()
                    let message = EchoMessage(uid: data["uid"] as? String ?? "",
                                              name: data["name"] as? String ?? "user",
                                              text: data["text"] as? String ?? "")
                    messages.append(message)
                }
                onChange(messages)
            }
    }

    // Saves one message and tells you if it worked
    static func sendMessage(matchID: String, text: String, completion: @escaping (Bool) -> Void) {
        let data: [String: Any] = [
            "uid": EchoService.uid,
            "name": EchoService.username,
            "text": text,
            "createdAt": FieldValue.serverTimestamp()
        ]
        EchoService.db.collection("echoMatches").document(matchID).collection("messages").addDocument(data: data) { error in
            if let error = error {
                print("Echo send error:", error)
            }
            completion(error == nil)
        }
    }
}
