//
//  SettingsViewController.swift
//  Legato
//

import UIKit
import FirebaseAuth
import UserNotifications

class SettingsViewController: UIViewController, UITextFieldDelegate {
    
    @IBOutlet weak var userIDTextField: UITextField!
    @IBOutlet weak var profileImageView: UIImageView!
    @IBOutlet weak var birthdayDatePicker: UIDatePicker!
    @IBOutlet weak var notificationSwitch: UISwitch!
    @IBOutlet weak var echoDistanceSegmentedControl: UISegmentedControl!
    
    // The distance choices, same as the Echo map
    let distanceOptions = [10, 25, 50, 100]
    
    // Fills in the fields with the saved settings
    override func viewDidLoad() {
        super.viewDidLoad()
        userIDTextField.delegate = self
        userIDTextField.text = Auth.auth().currentUser?.displayName
        notificationSwitch.isOn = SettingsService.notificationsOn
        echoDistanceSegmentedControl.selectedSegmentIndex = distanceOptions.firstIndex(of: EchoService.radiusMiles) ?? 1
        SettingsService.fetchBirthday { [weak self] birthday in
            if let birthday = birthday {
                self?.birthdayDatePicker.date = birthday
            }
        }
        // If notifications are blocked in the phone's Settings, show the switch as off
        Task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            if settings.authorizationStatus == .denied {
                notificationSwitch.isOn = false
                SettingsService.notificationsOn = false
            }
        }
    }

    // Asks for notification permission when the switch is turned on
    @IBAction func notificationSwitchChanged(_ sender: Any) {
        if !notificationSwitch.isOn {
            return
        }
        Task {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
            if !granted {
                notificationSwitch.isOn = false
                showNotificationsBlockedAlert()
            }
        }
    }

    // Tells the user notifications are blocked and offers to open the phone's Settings
    private func showNotificationsBlockedAlert() {
        let alert = UIAlertController(title: "Notifications are off",
                                      message: "Turn on notifications for Legato in the Settings app to get party reminders.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Not Now", style: .cancel))
        alert.addAction(UIAlertAction(title: "Open Settings", style: .default) { _ in
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        })
        present(alert, animated: true)
    }

    // Dismisses the keyboard when the user taps the return key
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
    
    // Checks the user ID, then saves the phone settings, user ID and birthday
    @IBAction func saveButtonTapped(_ sender: Any) {
        view.endEditing(true)
        let userID = userIDTextField.text ?? ""
        if let message = AuthValidator.userIDError(userID) {
            showAlert(title: "Invalid User ID", message: message)
            return
        }
        SettingsService.notificationsOn = notificationSwitch.isOn
        // Turning notifications off also cancels reminders that were already scheduled
        if !notificationSwitch.isOn {
            UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        }
        EchoService.radiusMiles = distanceOptions[echoDistanceSegmentedControl.selectedSegmentIndex]
        SettingsService.saveProfile(userID: userID, birthday: birthdayDatePicker.date) { [weak self] success in
            if success {
                self?.showAlert(title: "Saved", message: "Your settings were saved.")
            } else {
                self?.showAlert(title: "Couldn't save", message: "Couldn't save your User ID or birthday.")
            }
        }
    }
    
    // Displays an alert saying "Coming Soon" when the user taps to update their profile picture
    @IBAction func changePhotoTapped(_ sender: Any) {
        showAlert(title: "Coming Soon", message: "Changing your photo isn't available yet.")
    }
    
    // Displays an alert saying "Coming Soon" when the user taps to connect thier spotify account
    @IBAction func linkSpotifyTapped(_ sender: Any) {
        showAlert(title: "Coming Soon", message: "Linking your Spotify account isn't available yet.")
    }
    
    // Signs the current user out of firebase and brings user to the login screen
    @IBAction func logOutTapped(_ sender: Any) {
        do {
            try Auth.auth().signOut()
            view.window?.rootViewController?.dismiss(animated: true)
        } catch {
            self.showAlert(title: "Log out failed", message: error.localizedDescription)
        }
    }
    
    // Shows an alert to confirm that the user wants to delete thier account
    @IBAction func deleteAccountTapped(_ sender: Any) {
        let alert = UIAlertController(title: "Delete Account?", message: "This can't be undone.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            self?.deleteAccount()
        })
        present(alert, animated: true)
    }
    
    // Deletes the account, then goes back to the login screen
    private func deleteAccount() {
        SettingsService.deleteAccount { [weak self] error in
            if let error = error {
                if (error as NSError).code == AuthErrorCode.requiresRecentLogin.rawValue {
                    self?.showAlert(title: "Couldn't delete account", message: "Please log out, log back in, then try again.")
                } else {
                    self?.showAlert(title: "Couldn't delete account", message: AuthValidator.firebaseErrorMessage(error: error))
                }
                return
            }
            self?.view.window?.rootViewController?.dismiss(animated: true)
        }
    }
    
    // Helper function to help present the alert
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
