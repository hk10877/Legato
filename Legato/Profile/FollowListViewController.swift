//
//  FollowListViewController.swift
//  Legato
//

import FirebaseAuth
import UIKit

// Shows the people you follow or the people who follow you, picked with the switch at the top
class FollowListViewController: UITableViewController {

    // Following / Followers switch at the top of the list
    @IBOutlet weak var listControl: UISegmentedControl!

    var following: [UserSummary] = []
    var followers: [UserSummary] = []
    var newFollowers: [UserSummary] = []
    var followingSet: Set<String> = []
    // Follower IDs saved the last time you left this screen (nil the first time ever)
    var seenFollowerIDs: Set<String>?
    // True once the followers list has loaded at least once
    var followersLoaded = false
    // True once the Followers tab was opened, so new followers were really seen
    var viewedFollowers = false

    // Shown in a section that has nobody in it yet
    let emptyMessages = ["Not following anyone yet", "No followers yet"]

    // Makes the selected tab's text white, which the storyboard can't set
    override func viewDidLoad() {
        super.viewDidLoad()
        let onBlue = UIColor(named: "LegatoOnBlue") ?? .white
        listControl.setTitleTextAttributes([.foregroundColor: onBlue], for: .selected)
    }

    // The switch changed, so show the other list
    @IBAction func listChanged(_ sender: Any) {
        markFollowersViewed()
        tableView.reloadData()
    }

    // True when the Followers tab is picked
    func showingFollowers() -> Bool {
        return listControl.selectedSegmentIndex == 1
    }

    // Notes that the followers list was looked at
    func markFollowersViewed() {
        if showingFollowers() && followersLoaded {
            viewedFollowers = true
        }
    }

    // Puts the counts in the switch, like "Following (3)"
    func updateTabTitles() {
        listControl.setTitle("Following (\(following.count))", forSegmentAt: 0)
        if newFollowers.isEmpty {
            listControl.setTitle("Followers (\(followers.count))", forSegmentAt: 1)
        } else {
            listControl.setTitle("Followers (\(newFollowers.count) new)", forSegmentAt: 1)
        }
    }

    // Reads who you had already seen, then loads the lists
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        seenFollowerIDs = loadSeenFollowerIDs()
        loadLists()
    }

    // Remembers today's followers so they aren't new next time
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Leaving before the list loads would wrongly save nobody,
        // and new followers stay new until the Followers tab is opened
        guard followersLoaded && viewedFollowers else {
            return
        }
        let ids = followers.map { $0.uid }
        UserDefaults.standard.set(ids, forKey: seenFollowersKey())
    }

    // The phone storage name for this account's seen followers
    func seenFollowersKey() -> String {
        let uid = Auth.auth().currentUser?.uid ?? ""
        return "seenFollowers-\(uid)"
    }

    // Gives back the saved follower IDs, or nil if none were ever saved
    func loadSeenFollowerIDs() -> Set<String>? {
        guard let ids = UserDefaults.standard.stringArray(forKey: seenFollowersKey()) else {
            return nil
        }
        return Set(ids)
    }

    // Loads both lists from the database and works out who is new
    func loadLists() {
        UserProfileService.fetchMyProfile { _, followingIDs in
            self.followingSet = Set(followingIDs)
            UserProfileService.fetchUsers(uids: followingIDs) { people in
                self.following = people
                self.updateTabTitles()
                self.tableView.reloadData()
            }
        }
        UserProfileService.fetchFollowers { people in
            self.followers = people
            self.followersLoaded = true
            // The first time ever, nobody counts as new
            if let seen = self.seenFollowerIDs {
                self.newFollowers = people.filter { !seen.contains($0.uid) }
            } else {
                self.newFollowers = []
            }
            self.markFollowersViewed()
            self.updateTabTitles()
            self.tableView.reloadData()
        }
    }

    // True when the New followers section should be at the top of the Followers tab
    func showsNewSection() -> Bool {
        return showingFollowers() && !newFollowers.isEmpty
    }

    // Turns a table section into 0 = new, 1 = following, 2 = followers
    func listKind(for section: Int) -> Int {
        if !showingFollowers() {
            return 1
        }
        if showsNewSection() && section == 0 {
            return 0
        }
        return 2
    }

    // The people shown in a table section
    func people(in section: Int) -> [UserSummary] {
        let kind = listKind(for: section)
        if kind == 0 {
            return newFollowers
        } else if kind == 1 {
            return following
        }
        return followers
    }

    // Shows a simple alert with an OK button
    func showAlert(_ title: String, _ message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    // Asks Follow or Unfollow, then saves it and reloads both lists
    func showFollowAlert(for person: UserSummary) {
        let isFollowing = followingSet.contains(person.uid)
        let alert = UIAlertController(title: "@\(person.userID)", message: nil, preferredStyle: .alert)
        let actionTitle = isFollowing ? "Unfollow" : "Follow"
        let actionStyle: UIAlertAction.Style = isFollowing ? .destructive : .default
        alert.addAction(UIAlertAction(title: actionTitle, style: actionStyle) { _ in
            let finished: (Bool) -> Void = { success in
                if success {
                    self.loadLists()
                } else {
                    self.showAlert("Couldn't update", "Check your connection and try again.")
                }
            }
            if isFollowing {
                UserProfileService.unfollow(uid: person.uid, completion: finished)
            } else {
                UserProfileService.follow(uid: person.uid, completion: finished)
            }
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }

    // Two sections on Followers when someone is new, otherwise one
    override func numberOfSections(in tableView: UITableView) -> Int {
        return showsNewSection() ? 2 : 1
    }

    // Titles only when Followers is split into new and everyone
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard showsNewSection() else {
            return nil
        }
        let kind = listKind(for: section)
        if kind == 0 {
            return "New followers (\(newFollowers.count))"
        }
        return "All followers (\(followers.count))"
    }

    // One row for the empty message when a section has nobody
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return max(people(in: section).count, 1)
    }

    // Fills a row with a person, or the empty message
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "PersonCell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        let kind = listKind(for: indexPath.section)
        let list = people(in: indexPath.section)
        if list.isEmpty {
            content.text = emptyMessages[kind - 1]
            content.textProperties.color = UIColor(named: "LegatoMuted") ?? .secondaryLabel
            cell.selectionStyle = .none
        } else {
            let person = list[indexPath.row]
            content.text = "@\(person.userID)"
            content.textProperties.color = UIColor(named: "LegatoInk") ?? .label
            // In New followers and Followers, show who you already follow back
            if kind != 1 && followingSet.contains(person.uid) {
                content.secondaryText = "Following"
                content.secondaryTextProperties.color = UIColor(named: "LegatoBlue") ?? .systemBlue
            }
            cell.selectionStyle = .default
        }
        cell.contentConfiguration = content
        return cell
    }

    // Tapping a person asks to follow or unfollow them
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let list = people(in: indexPath.section)
        guard !list.isEmpty else {
            return
        }
        showFollowAlert(for: list[indexPath.row])
    }
}
