//
//  PartyListViewController.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

//  Root screen of the Listening Party tab.
//  - Banner when one of your parties is about to start
//  - For You: Live Now (with "See all") + Coming Up (with add-to-calendar)
//  - Following: people you follow + their live/upcoming parties
//  - My Parties: parties you host
//  - "+ Host a party" opens HostPartyViewController
//

import UIKit
import FirebaseFirestore

final class PartyListViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private enum Tab: Int {
        case forYou = 0, following, mine
    }

    private struct Section {
        let title: String
        var parties: [ListeningParty] = []
        var showsCalendar = false
        var isCollapsible = false
        var userIDs: [String] = []

        var isEmpty: Bool { parties.isEmpty && userIDs.isEmpty }
    }

    private static let collapsedLiveCount = 3

    private let bannerButton = UIButton(type: .system)
    private let tabControl = UISegmentedControl(items: ["For You", "Following", "My Parties"])
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let emptyLabel = UILabel()

    private var activeParties: [ListeningParty] = []
    private var myParties: [ListeningParty] = []
    private var following: Set<String> = []
    private var followingUserIDs: [String] = []
    private var showsAllLive = false
    private var sections: [Section] = []
    private var bannerParty: ListeningParty?

    private var listeners: [ListenerRegistration] = []
    private var refreshTask: Task<Void, Never>?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = PartyStyle.cream
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "+ Host a party",
            primaryAction: UIAction { [weak self] _ in self?.openHostScreen() }
        )
        buildLayout()
        startListening()
    }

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

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        refreshTask?.cancel()
    }

    private func buildLayout() {
        var bannerConfig = UIButton.Configuration.filled()
        bannerConfig.baseBackgroundColor = PartyStyle.yellow
        bannerConfig.baseForegroundColor = PartyStyle.ink
        bannerConfig.image = UIImage(systemName: "bell.fill")
        bannerConfig.imagePadding = 8
        bannerConfig.cornerStyle = .large
        bannerButton.configuration = bannerConfig
        bannerButton.isHidden = true
        bannerButton.addAction(UIAction { [weak self] _ in
            guard let party = self?.bannerParty else { return }
            self?.openRoom(partyID: party.id)
        }, for: .touchUpInside)

        tabControl.selectedSegmentIndex = Tab.forYou.rawValue
        tabControl.selectedSegmentTintColor = PartyStyle.blue
        tabControl.setTitleTextAttributes([.foregroundColor: PartyStyle.onBlue], for: .selected)
        tabControl.addAction(UIAction { [weak self] _ in
            self?.showsAllLive = false
            self?.rebuildSections()
        }, for: .valueChanged)

        let header = UIStackView(arrangedSubviews: [bannerButton, tabControl])
        header.axis = .vertical
        header.spacing = 12
        header.translatesAutoresizingMaskIntoConstraints = false

        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.textColor = PartyStyle.muted
        emptyLabel.font = .preferredFont(forTextStyle: .body)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.backgroundView = emptyLabel
        tableView.register(PartyCell.self, forCellReuseIdentifier: PartyCell.reuseID)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "BasicCell")
        tableView.dataSource = self
        tableView.delegate = self

        view.addSubview(header)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            header.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            tableView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 4),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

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

    private func canSee(_ party: ListeningParty) -> Bool {
        party.visibility == .everyone
            || party.hostUid == PartyService.shared.currentUid
            || following.contains(party.hostUid)
    }

    private func rebuildSections() {
        let visible = activeParties.filter { canSee($0) && !$0.isEnded }

        let newSections: [Section]
        switch Tab(rawValue: tabControl.selectedSegmentIndex) ?? .forYou {
        case .forYou:
            newSections = [
                Section(title: "Live Now", parties: visible.filter { $0.isLive }, isCollapsible: true),
                Section(title: "Coming Up", parties: visible.filter { $0.isUpcoming }, showsCalendar: true)
            ]
            emptyLabel.text = "No parties yet.\nHost one for a new album drop!"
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

    private func openHostScreen() {
        navigationController?.pushViewController(HostPartyViewController(), animated: true)
    }

    private func openRoom(partyID: String) {
        navigationController?.pushViewController(PartyRoomViewController(partyID: partyID), animated: true)
    }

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

    func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        sections[section].title
    }

    private func visiblePartyCount(_ section: Section) -> Int {
        guard section.isCollapsible, !showsAllLive else { return section.parties.count }
        return min(section.parties.count, Self.collapsedLiveCount)
    }

    private func hasSeeAllRow(_ section: Section) -> Bool {
        section.isCollapsible && !showsAllLive && section.parties.count > Self.collapsedLiveCount
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        let section = sections[section]
        if !section.userIDs.isEmpty { return section.userIDs.count }
        return visiblePartyCount(section) + (hasSeeAllRow(section) ? 1 : 0)
    }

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

