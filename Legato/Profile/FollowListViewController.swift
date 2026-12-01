//
//  FollowListViewController.swift
//  Legato
//

import FirebaseAuth
import UIKit

// Lists new followers, the people you follow and the people who follow you
class FollowListViewController: UITableViewController {

    var following: [UserSummary] = []
    var followers: [UserSummary] = []
    var newFollowers: [UserSummary] = []
    var followingSet: Set<String> = []
    // Follower IDs saved the last time you left this screen (nil the first time ever)
    var seenFollowerIDs: Set<String>?
    // True once the followers list has loaded at least once
    var followersLoaded = false

    // Shown in a section that has nobody in it yet
    let emptyMessages = ["Not following anyone yet", "No followers yet"]

    // Reads who you had already seen, then loads the lists
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        seenFollowerIDs = loadSeenFollowerIDs()
        loadLists()
    }

    // Remembers today's followers so they aren't new next time
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Leaving before the list loads would wrongly save nobody
        guard followersLoaded else {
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
            self.tableView.reloadData()
        }
    }

    // True when the New followers section should be at the top
    func showsNewSection() -> Bool {
        return !newFollowers.isEmpty
    }

    // Turns a table section into 0 = new, 1 = following, 2 = followers
    func listKind(for section: Int) -> Int {
        if showsNewSection() {
            return section
        }
        return section + 1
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

    // Three sections when someone is new, otherwise two
    override func numberOfSections(in tableView: UITableView) -> Int {
        return showsNewSection() ? 3 : 2
    }

    // Section titles with how many people are in each
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        let kind = listKind(for: section)
        if kind == 0 {
            return "New followers (\(newFollowers.count))"
        } else if kind == 1 {
            return "Following (\(following.count))"
        }
        return "Followers (\(followers.count))"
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
