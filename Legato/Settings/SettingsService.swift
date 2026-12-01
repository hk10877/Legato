//
//  SettingsService.swift
//  Legato
//

import FirebaseAuth
import FirebaseFirestore

// All the saving and loading for the Settings screen
class SettingsService {

    // The one shared database
    static let db = Firestore.firestore()

    // Whether party reminders are on (on to start with), saved on the phone
    static var notificationsOn: Bool {
        get {
            if UserDefaults.standard.object(forKey: "notificationsOn") == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: "notificationsOn")
        }
        set { UserDefaults.standard.set(newValue, forKey: "notificationsOn") }
    }

    // Gives back the saved birthday, or nil if there isn't one
    static func fetchBirthday(completion: @escaping (Date?) -> Void) {
        let uid = UserProfileService.myUid
        guard !uid.isEmpty else {
            completion(nil)
            return
        }
        db.collection("users").document(uid).getDocument { snapshot, error in
            if let error = error {
                print("Fetch birthday error:", error)
            }
            let timestamp = snapshot?.data()?["birthday"] as? Timestamp
            completion(timestamp?.dateValue())
        }
    }

    // Saves the user ID and birthday, then updates the account name
    static func saveProfile(userID: String, birthday: Date, completion: @escaping (Bool) -> Void) {
        let uid = UserProfileService.myUid
        guard !uid.isEmpty, let user = Auth.auth().currentUser else {
            completion(false)
            return
        }
        let data: [String: Any] = [
            "userID": userID,
            "userIDLower": userID.lowercased(),
            "birthday": Timestamp(date: birthday)
        ]
        db.collection("users").document(uid).setData(data, merge: true) { error in
            if let error = error {
                print("Save profile error:", error)
                completion(false)
                return
            }
            let changeRequest = user.createProfileChangeRequest()
            changeRequest.displayName = userID
            changeRequest.commitChanges { nameError in
                if let nameError = nameError {
                    print("Save name error:", nameError)
                }
                completion(nameError == nil)
            }
        }
    }

    // Deletes your user data, then your login account (puts the data back if that fails)
    static func deleteAccount(completion: @escaping (Error?) -> Void) {
        let uid = UserProfileService.myUid
        guard !uid.isEmpty, let user = Auth.auth().currentUser else {
            completion(nil)
            return
        }
        let doc = db.collection("users").document(uid)
        doc.getDocument { snapshot, error in
            if let error = error {
                completion(error)
                return
            }
            let oldData = snapshot?.data()
            doc.delete { deleteError in
                if let deleteError = deleteError {
                    completion(deleteError)
                    return
                }
                user.delete { authError in
                    if authError != nil, let oldData = oldData {
                        doc.setData(oldData)
                    }
                    completion(authError)
                }
            }
        }
    }
}
