//
//  PartyListViewController.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import UIKit
import FirebaseFirestore

// The Listening Party tab. It lists parties and lets you host one.
final class PartyListViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    // The three tabs at the top
    private enum Tab: Int {
        case forYou = 0, following, mine
    }

    // One section of the list, like Live Now or Coming Up
    private struct Section {
        let title: String
        var parties: [ListeningParty] = []
        var showsCalendar = false
        var isCollapsible = false
        var userIDs: [String] = []

        var isEmpty: Bool { parties.isEmpty && userIDs.isEmpty }
    }

    private static let collapsedLiveCount = 3

    // Connected to views in Party.storyboard
    @IBOutlet weak var bannerButton: UIButton!
    @IBOutlet weak var tabControl: UISegmentedControl!
    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var emptyLabel: UILabel!

    private var activeParties: [ListeningParty] = []
    private var myParties: [ListeningParty] = []
    private var following: Set<String> = []
    private var followingUserIDs: [String] = []
    private var showsAllLive = false
    private var sections: [Section] = []
    private var bannerParty: ListeningParty?

    private var listeners: [ListenerRegistration] = []
    private var refreshTask: Task<Void, Never>?

    // Start loading parties
    override func viewDidLoad() {
        super.viewDidLoad()
        // The storyboard can't set the selected tab's text color, so set it here
        tabControl.setTitleTextAttributes([.foregroundColor: PartyStyle.onBlue], for: .selected)
        startListening()
    }

    // Load who you follow and refresh the list every 15 seconds
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        PartyService.shared.saveMyProfile()
        PartyService.shared.fetchFollowing { [weak self] ids in
            self?.following = ids
            self?.rebuildSections()
            PartyService.shared.fetchUserIDs(for: ids) { names in
                self?.followingUserIDs = names
                self?.rebuildSections()
            }
        }
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15))
                guard let self else { return }
                self.rebuildSections()
            }
        }
    }

    // Stop refreshing when you leave
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        refreshTask?.cancel()
    }

    // The yellow banner opens the party that starts soon
    @IBAction func bannerTapped(_ sender: Any) {
        guard let party = bannerParty else { return }
        openRoom(partyID: party.id)
    }

    // You picked For You, Following or My Parties
    @IBAction func tabChanged(_ sender: Any) {
        showsAllLive = false
        rebuildSections()
    }

    // Keep the party lists up to date
    private func startListening() {
        listeners.append(PartyService.shared.listenToActiveParties { [weak self] parties in
            self?.activeParties = parties
            self?.rebuildSections()
        })
        if let mine = PartyService.shared.listenToMyParties(onChange: { [weak self] parties in
            self?.myParties = parties
            self?.rebuildSections()
        }) {
            listeners.append(mine)
        }
    }

    // You can see a party if it's public, yours, or from someone you follow
    private func canSee(_ party: ListeningParty) -> Bool {
        party.visibility == .everyone
            || party.hostUid == PartyService.shared.currentUid
            || following.contains(party.hostUid)
    }

    // Build the sections for the tab you picked
    private func rebuildSections() {
        let visible = activeParties.filter { canSee($0) && !$0.isEnded }

        let newSections: [Section]
        switch Tab(rawValue: tabControl.selectedSegmentIndex) ?? .forYou {
        case .forYou:
            // parties other people are hosting: live ones first, then upcoming ones by start time
            let others = visible.filter { $0.hostUid != PartyService.shared.currentUid }
            let live = others.filter { $0.isLive }
            let upcoming = others.filter { $0.isUpcoming }
            newSections = [
                Section(title: "", parties: live + upcoming, showsCalendar: true)
            ]
            emptyLabel.text = "Nobody is hosting a party right now.\nHost one for a new album drop!"
        case .following:
            let fromFollowing = visible.filter { following.contains($0.hostUid) }
            newSections = [
                Section(title: "Following", userIDs: followingUserIDs),
                Section(title: "Live Now", parties: fromFollowing.filter { $0.isLive }, isCollapsible: true),
                Section(title: "Coming Up", parties: fromFollowing.filter { $0.isUpcoming }, showsCalendar: true)
            ]
            emptyLabel.text = following.isEmpty
                ? "Follow people to see their parties here."
                : "Nobody you follow is hosting right now."
        case .mine:
            newSections = [
                Section(title: "Hosting", parties: myParties.filter { !$0.isEnded }, showsCalendar: true),
                Section(title: "Past Parties", parties: myParties.filter { $0.isEnded })
            ]
            emptyLabel.text = "You haven't hosted a party yet.\nTap “+ Host a party” to start one."
        }

        sections = newSections.filter { !$0.isEmpty }
        emptyLabel.isHidden = !sections.isEmpty
        tableView.reloadData()
        updateBanner()
    }

    // Show the banner if one of your parties starts within an hour
    private func updateBanner() {
        bannerParty = myParties
            .filter { $0.isUpcoming && $0.startAt.timeIntervalSinceNow < 3600 }
            .min(by: { $0.startAt < $1.startAt })

        guard let party = bannerParty else {
            bannerButton.isHidden = true
            return
        }
        let minutes = max(1, Int((party.startAt.timeIntervalSinceNow / 60).rounded(.up)))
        bannerButton.configuration?.title = "\(party.name) starts in \(minutes) min ›"
        bannerButton.isHidden = false
    }

    // Open the Party Room
    private func openRoom(partyID: String) {
        performSegue(withIdentifier: "showRoom", sender: partyID)
    }

    // Tells the party room which party to open
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showRoom",
           let room = segue.destination as? PartyRoomViewController,
           let partyID = sender as? String {
            room.partyID = partyID
        }
    }

    // Ask for calendar access, then add the party
    private func addToCalendar(_ party: ListeningParty) {
        Task {
            guard await PartyCalendar.requestAccess() else {
                showPartyAlert(title: "Calendar access needed",
                               message: "Allow Legato to add events in Settings › Privacy › Calendars.")
                return
            }
            let event = PartyCalendar.makeEvent(for: party)
            let alert = UIAlertController(title: "\(party.name) added to Calendar",
                                          message: party.startAt.formatted(date: .abbreviated, time: .shortened),
                                          preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Undo", style: .cancel))
            alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
                do {
                    try PartyCalendar.save(event)
                } catch {
                    self?.showPartyAlert(title: "Couldn't save to Calendar", message: error.localizedDescription)
                }
            })
            present(alert, animated: true)
        }
    }

    // One table section for each list section
    func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    // Section titles like Live Now (a section with no title gets no header)
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        let title = sections[section].title
        return title.isEmpty ? nil : title
    }

    // Live Now shows only 3 parties until you tap See all
    private func visiblePartyCount(_ section: Section) -> Int {
        guard section.isCollapsible, !showsAllLive else { return section.parties.count }
        return min(section.parties.count, Self.collapsedLiveCount)
    }

    // True if Live Now needs a See all row
    private func hasSeeAllRow(_ section: Section) -> Bool {
        section.isCollapsible && !showsAllLive && section.parties.count > Self.collapsedLiveCount
    }

    // Rows for people or parties, plus the See all row
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        let section = sections[section]
        if !section.userIDs.isEmpty { return section.userIDs.count }
        return visiblePartyCount(section) + (hasSeeAllRow(section) ? 1 : 0)
    }

    // Show a person, the See all row, or a party
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let section = sections[indexPath.section]

        if !section.userIDs.isEmpty {
            let cell = tableView.dequeueReusableCell(withIdentifier: "BasicCell", for: indexPath)
            var content = cell.defaultContentConfiguration()
            content.image = UIImage(systemName: "person.crop.circle.fill")
            content.imageProperties.tintColor = PartyStyle.blue
            content.text = "@\(section.userIDs[indexPath.row])"
            cell.contentConfiguration = content
            cell.backgroundColor = PartyStyle.surface
            cell.selectionStyle = .none
            cell.accessoryType = .none
            return cell
        }

        if indexPath.row >= visiblePartyCount(section) {
            let cell = tableView.dequeueReusableCell(withIdentifier: "BasicCell", for: indexPath)
            var content = cell.defaultContentConfiguration()
            content.text = "See all \(section.parties.count) live parties"
            content.textProperties.color = PartyStyle.blue
            content.textProperties.alignment = .center
            cell.contentConfiguration = content
            cell.backgroundColor = PartyStyle.surface
            cell.selectionStyle = .default
            cell.accessoryType = .none
            return cell
        }

        let cell = tableView.dequeueReusableCell(withIdentifier: PartyCell.reuseID, for: indexPath) as! PartyCell
        let party = section.parties[indexPath.row]
        cell.configure(with: party, showsCalendar: section.showsCalendar && party.isUpcoming)
        cell.onCalendarTapped = { [weak self] in self?.addToCalendar(party) }
        return cell
    }

    // Tap See all to show more, or tap a party to open it
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let section = sections[indexPath.section]
        guard section.userIDs.isEmpty else { return }
        if indexPath.row >= visiblePartyCount(section) {
            showsAllLive = true
            rebuildSections()
            return
        }
        openRoom(partyID: section.parties[indexPath.row].id)
    }
}

