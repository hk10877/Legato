//
//  HostPartyViewController.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import UIKit

// The Host a Party form
final class HostPartyViewController: UIViewController, UITextFieldDelegate {
    // Connected to views in Party.storyboard
    @IBOutlet weak var scrollView: UIScrollView!
    @IBOutlet weak var scrollBottomConstraint: NSLayoutConstraint!
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var albumButton: UIButton!
    @IBOutlet weak var nameField: UITextField!
    @IBOutlet weak var descriptionField: UITextField!
    @IBOutlet var vibeButtons: [UIButton]!
    @IBOutlet weak var whenControl: UISegmentedControl!
    @IBOutlet weak var datePicker: UIDatePicker!
    @IBOutlet weak var dateRow: UIStackView!
    @IBOutlet weak var whoControl: UISegmentedControl!
    @IBOutlet weak var submitButton: UIButton!

    private var selectedAlbum: AlbumResult?
    private var selectedTracks: [PartyTrack] = []

    // Set up the form
    override func viewDidLoad() {
        super.viewDidLoad()
        // Keep the form above the keyboard
        scrollBottomConstraint.isActive = false
        scrollView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor).isActive = true

        // The start time can't be in the past. It starts one hour from now.
        datePicker.minimumDate = Date()
        datePicker.date = Date().addingTimeInterval(3600)

        // Selected vibes turn blue
        for button in vibeButtons {
            button.configurationUpdateHandler = { button in
                button.configuration?.baseBackgroundColor = button.isSelected ? PartyStyle.blue : PartyStyle.surface
                button.configuration?.baseForegroundColor = button.isSelected ? PartyStyle.onBlue : PartyStyle.ink
            }
        }
        updateWhen()
    }

    // Pressing Done closes the keyboard
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    // You picked Start Now or Schedule
    @IBAction func whenChanged(_ sender: Any) {
        updateWhen()
    }

    // The Start Party or Schedule Party button
    @IBAction func submitTapped(_ sender: Any) {
        submit()
    }

    // Show the date only for Schedule and change the button text
    private func updateWhen() {
        let startsNow = whenControl.selectedSegmentIndex == 0
        dateRow.isHidden = startsNow
        submitButton.configuration?.title = startsNow ? "Start Party" : "Schedule Party"
    }

    // Tell the album picker what to do with the album you pick
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showAlbumPicker", let picker = segue.destination as? AlbumPickerViewController {
            picker.onPick = { [weak self] album, tracks in
                self?.selectAlbum(album, tracks: tracks)
            }
        }
    }

    // Fill in the form with the album you picked
    private func selectAlbum(_ album: AlbumResult, tracks: [PartyTrack]) {
        selectedAlbum = album
        selectedTracks = tracks
        albumButton.configuration?.title = album.title
        albumButton.configuration?.subtitle = "\(album.artist) · \(tracks.count) songs"

        if (nameField.text ?? "").isEmpty {
            nameField.text = "\(album.title) Release Party"
        }

        let earliest = max(Date(), album.releaseDate)
        datePicker.minimumDate = earliest
        if datePicker.date < earliest { datePicker.date = earliest }
        let isUnreleased = album.releaseDate > Date()
        whenControl.setEnabled(!isUnreleased, forSegmentAt: 0)
        if isUnreleased { whenControl.selectedSegmentIndex = 1 }
        updateWhen()

        if let url = album.artworkURL {
            Task { [weak self] in
                guard let image = await ImageLoader.shared.image(for: url) else { return }
                self?.coverImageView.contentMode = .scaleAspectFill
                self?.coverImageView.image = image
            }
        }
    }

    // Check the form and create the party
    private func submit() {
        view.endEditing(true)
        guard let album = selectedAlbum, !selectedTracks.isEmpty else {
            showPartyAlert(title: "Pick an album", message: "Listening parties are only for album releases. Choose one first.")
            return
        }
        let name = (nameField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            showPartyAlert(title: "Name your party")
            return
        }

        let startsNow = whenControl.selectedSegmentIndex == 0
        let startAt = startsNow ? Date() : datePicker.date
        let vibes = vibeButtons.filter { $0.isSelected }.compactMap { $0.configuration?.title }
        let visibility: PartyVisibility = whoControl.selectedSegmentIndex == 0 ? .everyone : .followers

        submitButton.isEnabled = false
        PartyService.shared.createParty(name: name,
                                        description: descriptionField.text ?? "",
                                        vibes: vibes,
                                        album: album,
                                        tracks: selectedTracks,
                                        startAt: startAt,
                                        visibility: visibility) { [weak self] result in
            guard let self else { return }
            self.submitButton.isEnabled = true
            switch result {
            case .failure(let error):
                self.showPartyAlert(title: "Couldn't create party", message: error.localizedDescription)
            case .success(let partyID):
                if startsNow {
                    self.replaceSelfWithRoom(partyID: partyID)
                } else {
                    if SettingsService.notificationsOn {
                        PartyReminder.schedule(partyID: partyID, name: name, startAt: startAt)
                    }
                    self.showPartyAlert(title: "Party scheduled 🎉",
                                        message: "You have successfully scheduled your party!") {
                        self.navigationController?.popViewController(animated: true)
                    }
                }
            }
        }
    }

    // Swap this form for the Party Room, so Back goes to the party list
    private func replaceSelfWithRoom(partyID: String) {
        guard let nav = navigationController,
              let room = storyboard?.instantiateViewController(withIdentifier: "PartyRoomViewController") as? PartyRoomViewController else {
            return
        }
        room.partyID = partyID
        var controllers = nav.viewControllers
        controllers.removeLast()
        controllers.append(room)
        nav.setViewControllers(controllers, animated: true)
    }
}
