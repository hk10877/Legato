//
//  SettingsViewController.swift
//  Legato
//

import UIKit
import FirebaseAuth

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
