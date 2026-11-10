//
//  FindPeopleViewController.swift
//  Legato
//

import UIKit

// Search for people by user ID and follow or unfollow them
class FindPeopleViewController: UITableViewController, UISearchBarDelegate {

    @IBOutlet weak var searchBar: UISearchBar!

    var results: [UserSummary] = []
    var followingSet: Set<String> = []
    var searchText = ""

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        UserProfileService.fetchMyProfile { _, following in
            self.followingSet = Set(following)
            self.tableView.reloadData()
        }
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        self.searchText = searchText
        UserProfileService.searchUsers(text: searchText) { people in
            // Skip an older search that finished after a newer one started
            guard searchText == self.searchText else {
                return
            }
            self.results = people
            self.tableView.reloadData()
        }
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }

    func showAlert(_ title: String, _ message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    // Asks Follow or Unfollow, then saves it
    func showFollowAlert(for person: UserSummary) {
        let isFollowing = followingSet.contains(person.uid)
        let alert = UIAlertController(title: "@\(person.userID)", message: nil, preferredStyle: .alert)
        let actionTitle = isFollowing ? "Unfollow" : "Follow"
        let actionStyle: UIAlertAction.Style = isFollowing ? .destructive : .default
        alert.addAction(UIAlertAction(title: actionTitle, style: actionStyle) { _ in
            let finished: (Bool) -> Void = { success in
                if success {
                    if isFollowing {
                        self.followingSet.remove(person.uid)
                    } else {
                        self.followingSet.insert(person.uid)
                    }
                    self.tableView.reloadData()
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

    // One row for a message when there are no results
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return max(results.count, 1)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "PersonCell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        if results.isEmpty {
            let typed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            content.text = typed.isEmpty ? "Type a user ID to search" : "No one found"
            content.textProperties.color = UIColor(named: "LegatoMuted") ?? .secondaryLabel
            cell.selectionStyle = .none
        } else {
            let person = results[indexPath.row]
            content.text = "@\(person.userID)"
            content.textProperties.color = UIColor(named: "LegatoInk") ?? .label
            if followingSet.contains(person.uid) {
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
        guard !results.isEmpty else {
            return
        }
        searchBar.resignFirstResponder()
        showFollowAlert(for: results[indexPath.row])
    }
}
