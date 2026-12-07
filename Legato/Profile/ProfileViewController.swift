//
//  ProfileViewController.swift
//  Legato
//

import UIKit
import FirebaseAuth
import FirebaseFirestore

class ProfileViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate {

    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var usernameLabel: UILabel!
    @IBOutlet weak var followCountsLabel: UILabel!
    @IBOutlet weak var bioLabel: UILabel!
    @IBOutlet weak var profileImageView: UIImageView!

    // Row items for each activity section
    let sectionTitles = ["Recently Viewed", "My Ratings", "Listening Parties"]
    // Shown in a section that has nothing in it yet
    let emptyMessages = ["Nothing viewed yet", "No ratings yet", "No parties yet"]

    var recentSongs: [ProfileSong] = []
    var ratedSongs: [ProfileSong] = []
    var myParties: [ListeningParty] = []
    var partiesListener: ListenerRegistration?
    var bio = ""
    var followingCount = 0
    var followersCount = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.dataSource = self
        tableView.delegate = self
        // Tapping the bio opens the Edit Bio pop-up
        bioLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(bioTapped)))
        
        // Tapping the profile picture opens the Upload Picture menu
        profileImageView.isUserInteractionEnabled = true
        profileImageView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(photoTapped)))
        
        addFollowButton()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Display userID from firebase auth
        if let userID = Auth.auth().currentUser?.displayName {
            usernameLabel.text = "@\(userID)"
        }
        
        // Show the saved profile photo (picked in Settings)
        UserProfileService.fetchPhoto(uid: UserProfileService.myUid) { photo in
            if let photo = photo {
                self.profileImageView.image = photo
            }
        }
        
        loadProfile()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        partiesListener?.remove()
        partiesListener = nil
    }

    // Reloads the bio, the follow counts and all three sections
    func loadProfile() {
        UserProfileService.fetchMyProfile { bio, following in
            self.bio = bio
            self.followingCount = following.count
            self.showBio()
            self.showCounts()
        }
        UserProfileService.fetchFollowers { followers in
            self.followersCount = followers.count
            self.showCounts()
        }
        UserProfileService.fetchRecentlyViewed { songs in
            self.recentSongs = songs
            self.tableView.reloadData()
        }
        UserProfileService.fetchMyRatings { songs in
            self.ratedSongs = songs
            self.tableView.reloadData()
        }
        partiesListener?.remove()
        partiesListener = PartyService.shared.listenToMyParties { parties in
            // Only parties that are live or still coming up
            let current = parties.filter { $0.isLive || $0.isUpcoming }
            self.myParties = Array(current.prefix(5))
            self.tableView.reloadData()
        }
    }

    func showCounts() {
        // "1 Follower" but "0 Followers" and "2 Followers"
        let followerWord = followersCount == 1 ? "Follower" : "Followers"
        followCountsLabel.text = "\(followingCount) Following · \(followersCount) \(followerWord)"
    }

    func showBio() {
        if bio.isEmpty {
            bioLabel.text = "Tap to add a bio"
            bioLabel.textColor = UIColor(named: "LegatoMuted")
        } else {
            bioLabel.text = bio
            bioLabel.textColor = UIColor(named: "LegatoInk")
        }
    }

    func showAlert(_ title: String, _ message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    // Person-with-plus button next to the gear; it opens a menu with the two follow screens
    func addFollowButton() {
        let findPeople = UIAction(title: "Find People", image: UIImage(systemName: "magnifyingglass")) { _ in
            self.openScreen("FindPeopleViewController")
        }
        let followList = UIAction(title: "Following & Followers", image: UIImage(systemName: "person.2")) { _ in
            self.openScreen("FollowListViewController")
        }
        let menu = UIMenu(children: [findPeople, followList])
        let followButton = UIBarButtonItem(title: nil, image: UIImage(systemName: "person.badge.plus"), primaryAction: nil, menu: menu)
        if let gearButton = navigationItem.rightBarButtonItem {
            navigationItem.rightBarButtonItems = [gearButton, followButton]
        } else {
            navigationItem.rightBarButtonItem = followButton
        }
    }

    // Opens another screen from Profile.storyboard by its storyboard ID
    func openScreen(_ identifier: String) {
        guard let screen = storyboard?.instantiateViewController(withIdentifier: identifier) else {
            return
        }
        navigationController?.pushViewController(screen, animated: true)
    }
    
    // Shows a menu with Upload Picture when the profile picture is tapped
    @objc func photoTapped() {
        let sheet = UIAlertController(title: "Profile Picture", message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "Upload Picture", style: .default) { _ in
            self.openPhotoLibrary()
        })
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.popoverPresentationController?.sourceView = profileImageView
        present(sheet, animated: true)
    }

    // Opens the photo gallery so the user can pick (and square-crop) a picture
    func openPhotoLibrary() {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.allowsEditing = true
        picker.delegate = self
        present(picker, animated: true)
    }

    // Shows the picked photo right away, then saves it to Firestore
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true) {
            guard let image = (info[.editedImage] ?? info[.originalImage]) as? UIImage else {
                return
            }
            let oldPhoto = self.profileImageView.image
            self.profileImageView.image = UserProfileService.circlePhoto(UserProfileService.squarePhoto(image))
            UserProfileService.savePhoto(image) { saved in
                if !saved {
                    self.profileImageView.image = oldPhoto
                    self.showAlert("Couldn't save photo", "Check your connection and try again.")
                }
            }
        }
    }

    // Closes the gallery if the user taps Cancel
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
    

    @objc func bioTapped() {
        let alert = UIAlertController(title: "Edit Bio",
                                      message: "Up to \(UserProfileService.bioLimit) characters.",
                                      preferredStyle: .alert)
        alert.addTextField { textField in
            textField.text = self.bio
            textField.placeholder = "Tell people about your music taste"
            textField.delegate = self
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak alert] _ in
            let text = alert?.textFields?.first?.text ?? ""
            UserProfileService.saveBio(text) { saved in
                if saved {
                    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    self.bio = String(trimmed.prefix(UserProfileService.bioLimit))
                    self.showBio()
                } else {
                    self.showAlert("Couldn't save bio", "Check your connection and try again.")
                }
            }
        })
        present(alert, animated: true)
    }

    // Keeps the bio at or under the limit; a long paste is cut to fit
    func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
        let current = textField.text ?? ""
        guard let textRange = Range(range, in: current) else {
            return false
        }
        let updated = current.replacingCharacters(in: textRange, with: string)
        if updated.count > UserProfileService.bioLimit {
            textField.text = String(updated.prefix(UserProfileService.bioLimit))
            return false
        }
        return true
    }

    // Turns a 1 to 10 rating into stars, for example 7 is ★★★½☆
    func stars(for value: Int) -> String {
        let halfStars = min(max(value, 0), 10)
        var text = String(repeating: "★", count: halfStars / 2)
        if halfStars % 2 == 1 {
            text += "½"
        }
        let used = halfStars / 2 + halfStars % 2
        text += String(repeating: "☆", count: 5 - used)
        return text
    }

    // How many real rows a section has
    func rowCount(for section: Int) -> Int {
        if section == 0 {
            return recentSongs.count
        } else if section == 1 {
            return ratedSongs.count
        }
        return myParties.count
    }

    // Opens a song on Now Playing
    func openSong(_ song: ProfileSong) {
        let albumStoryboard = UIStoryboard(name: "Album", bundle: nil)
        guard let nowPlaying = albumStoryboard.instantiateViewController(withIdentifier: "NowPlayingViewController") as? NowPlayingViewController else {
            return
        }
        nowPlaying.songID = song.songID
        nowPlaying.albumID = song.albumID
        navigationController?.pushViewController(nowPlaying, animated: true)
    }

    // Returns the total number of sections in the profile table view
    func numberOfSections(in tableView: UITableView) -> Int {
        return sectionTitles.count
    }

    // Returns the header title string for each section
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return sectionTitles[section]
    }

    // One row for the empty message when a section has nothing
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return max(rowCount(for: section), 1)
    }

    // Dequeues and configures a reuseable cell to display the activity item
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ProfileCell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        if rowCount(for: indexPath.section) == 0 {
            content.text = emptyMessages[indexPath.section]
            content.textProperties.color = UIColor(named: "LegatoMuted") ?? .secondaryLabel
            cell.selectionStyle = .none
            cell.accessoryType = .none
        } else {
            content.textProperties.color = UIColor(named: "LegatoInk") ?? .label
            content.secondaryTextProperties.color = UIColor(named: "LegatoMuted") ?? .secondaryLabel
            cell.selectionStyle = .default
            cell.accessoryType = .disclosureIndicator
            if indexPath.section == 0 {
                let song = recentSongs[indexPath.row]
                content.text = "\(song.title) - \(song.artist)"
            } else if indexPath.section == 1 {
                let song = ratedSongs[indexPath.row]
                content.text = "\(song.title) - \(song.artist)"
                content.secondaryText = stars(for: song.ratingValue ?? 0)
                content.secondaryTextProperties.color = UIColor(named: "LegatoBlue") ?? .systemBlue
            } else {
                let party = myParties[indexPath.row]
                content.text = party.name
                content.secondaryText = party.startAt.formatted(date: .abbreviated, time: .shortened)
            }
        }
        cell.contentConfiguration = content
        return cell
    }

    // Songs open Now Playing; parties open the party room
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard rowCount(for: indexPath.section) > 0 else {
            return
        }
        if indexPath.section == 0 {
            openSong(recentSongs[indexPath.row])
        } else if indexPath.section == 1 {
            openSong(ratedSongs[indexPath.row])
        } else {
            let party = myParties[indexPath.row]
            // Load the Party Room from Party.storyboard
            let partyStoryboard = UIStoryboard(name: "Party", bundle: nil)
            guard let room = partyStoryboard.instantiateViewController(withIdentifier: "PartyRoomViewController") as? PartyRoomViewController else {
                return
            }
            room.partyID = party.id
            navigationController?.pushViewController(room, animated: true)
        }
    }
}
