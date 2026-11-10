//
//  FollowListViewController.swift
//  Legato
//

import UIKit

// Two lists: the people you follow and the people who follow you
class FollowListViewController: UITableViewController {

    var following: [UserSummary] = []
    var followers: [UserSummary] = []
    var followingSet: Set<String> = []

    // Shown in a section that has nobody in it yet
    let emptyMessages = ["Not following anyone yet", "No followers yet"]

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        loadLists()
    }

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
            self.tableView.reloadData()
        }
    }

    func people(in section: Int) -> [UserSummary] {
        return section == 0 ? following : followers
    }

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

    override func numberOfSections(in tableView: UITableView) -> Int {
        return 2
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if section == 0 {
            return "Following (\(following.count))"
        }
        return "Followers (\(followers.count))"
    }

    // One row for the empty message when a section has nobody
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return max(people(in: section).count, 1)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "PersonCell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        let list = people(in: indexPath.section)
        if list.isEmpty {
            content.text = emptyMessages[indexPath.section]
            content.textProperties.color = UIColor(named: "LegatoMuted") ?? .secondaryLabel
            cell.selectionStyle = .none
        } else {
            let person = list[indexPath.row]
            content.text = "@\(person.userID)"
            content.textProperties.color = UIColor(named: "LegatoInk") ?? .label
            // In Followers, show who you already follow back
            if indexPath.section == 1 && followingSet.contains(person.uid) {
                content.secondaryText = "Following"
                content.secondaryTextProperties.color = UIColor(named: "LegatoBlue") ?? .systemBlue
            }
            cell.selectionStyle = .default
        }
        cell.contentConfiguration = content
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let list = people(in: indexPath.section)
        guard !list.isEmpty else {
            return
        }
        showFollowAlert(for: list[indexPath.row])
    }
}
