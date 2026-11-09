//
//  HostPartyViewController.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import UIKit

final class HostPartyViewController: UIViewController, UITextFieldDelegate {
    private var selectedAlbum: AlbumResult?
    private var selectedTracks: [PartyTrack] = []

    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private let coverView = UIImageView()
    private let albumButton = UIButton(type: .system)
    private let nameField = UITextField()
    private let descriptionField = UITextField()
    private var vibeButtons: [UIButton] = []
    private let whenControl = UISegmentedControl(items: ["Start Now", "Schedule"])
    private let datePicker = UIDatePicker()
    private let dateRow = UIStackView()
    private let whoControl = UISegmentedControl(items: ["Everyone", "Followers"])
    private let submitButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Host a Party"
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = PartyStyle.cream
        buildLayout()
        updateWhen()
    }

    private func buildLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.keyboardDismissMode = .interactive
        view.addSubview(scrollView)

        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20)
        ])

        coverView.image = UIImage(systemName: "photo.on.rectangle")
        coverView.tintColor = PartyStyle.muted
        coverView.contentMode = .center
        coverView.backgroundColor = PartyStyle.surface
        coverView.layer.cornerRadius = 12
        coverView.clipsToBounds = true
        coverView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            coverView.widthAnchor.constraint(equalToConstant: 160),
            coverView.heightAnchor.constraint(equalToConstant: 160)
        ])
        let coverRow = UIStackView(arrangedSubviews: [coverView])
        coverRow.axis = .vertical
        coverRow.alignment = .center
        stack.addArrangedSubview(coverRow)

        stack.addArrangedSubview(sectionLabel("Album Release"))
        var albumConfig = UIButton.Configuration.tinted()
        albumConfig.title = "Choose an album release"
        albumConfig.image = UIImage(systemName: "chevron.right")
        albumConfig.imagePlacement = .trailing
        albumConfig.imagePadding = 8
        albumConfig.baseForegroundColor = PartyStyle.blue
        albumConfig.titleAlignment = .leading
        albumButton.configuration = albumConfig
        albumButton.contentHorizontalAlignment = .leading
        albumButton.addAction(UIAction { [weak self] _ in self?.openAlbumPicker() }, for: .touchUpInside)
        stack.addArrangedSubview(albumButton)

        stack.addArrangedSubview(sectionLabel("Party Name"))
        styleField(nameField, placeholder: "e.g. SOS Release Night")
        stack.addArrangedSubview(nameField)
        stack.addArrangedSubview(sectionLabel("Description"))
        styleField(descriptionField, placeholder: "What's the vibe?")
        stack.addArrangedSubview(descriptionField)

        stack.addArrangedSubview(sectionLabel("Pick a Vibe"))
        let vibeStack = UIStackView()
        vibeStack.spacing = 8
        vibeStack.translatesAutoresizingMaskIntoConstraints = false
        for vibe in PartyConfig.vibes {
            let button = UIButton(configuration: .filled())
            button.configuration?.title = vibe
            button.configuration?.cornerStyle = .capsule
            button.changesSelectionAsPrimaryAction = true
            button.configurationUpdateHandler = { button in
                button.configuration?.baseBackgroundColor = button.isSelected ? PartyStyle.blue : PartyStyle.surface
                button.configuration?.baseForegroundColor = button.isSelected ? PartyStyle.onBlue : PartyStyle.ink
            }
            vibeButtons.append(button)
            vibeStack.addArrangedSubview(button)
        }
        let vibeScroll = UIScrollView()
        vibeScroll.showsHorizontalScrollIndicator = false
        vibeScroll.addSubview(vibeStack)
        NSLayoutConstraint.activate([
            vibeScroll.heightAnchor.constraint(equalToConstant: 36),
            vibeStack.topAnchor.constraint(equalTo: vibeScroll.contentLayoutGuide.topAnchor),
            vibeStack.bottomAnchor.constraint(equalTo: vibeScroll.contentLayoutGuide.bottomAnchor),
            vibeStack.leadingAnchor.constraint(equalTo: vibeScroll.contentLayoutGuide.leadingAnchor),
            vibeStack.trailingAnchor.constraint(equalTo: vibeScroll.contentLayoutGuide.trailingAnchor),
            vibeStack.heightAnchor.constraint(equalTo: vibeScroll.frameLayoutGuide.heightAnchor)
        ])
        stack.addArrangedSubview(vibeScroll)

        stack.addArrangedSubview(sectionLabel("When"))
        whenControl.selectedSegmentIndex = 0
        whenControl.addAction(UIAction { [weak self] _ in self?.updateWhen() }, for: .valueChanged)
        stack.addArrangedSubview(whenControl)

        datePicker.datePickerMode = .dateAndTime
        datePicker.preferredDatePickerStyle = .compact
        datePicker.minimumDate = Date()
        datePicker.date = Date().addingTimeInterval(3600)
        let startsLabel = UILabel()
        startsLabel.text = "Starts"
        startsLabel.textColor = PartyStyle.ink
        dateRow.addArrangedSubview(startsLabel)
        dateRow.addArrangedSubview(datePicker)
        dateRow.spacing = 12
        stack.addArrangedSubview(dateRow)

        stack.addArrangedSubview(sectionLabel("Who Can Join"))
        whoControl.selectedSegmentIndex = 0
        stack.addArrangedSubview(whoControl)

        var submitConfig = UIButton.Configuration.filled()
        submitConfig.baseBackgroundColor = PartyStyle.blue
        submitConfig.baseForegroundColor = PartyStyle.onBlue
        submitConfig.cornerStyle = .capsule
        submitConfig.buttonSize = .large
        submitButton.configuration = submitConfig
        submitButton.addAction(UIAction { [weak self] _ in self?.submit() }, for: .touchUpInside)
        stack.setCustomSpacing(24, after: whoControl)
        stack.addArrangedSubview(submitButton)
    }

    private func sectionLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .preferredFont(forTextStyle: .headline)
        label.textColor = PartyStyle.ink
        return label
    }

    private func styleField(_ field: UITextField, placeholder: String) {
        field.placeholder = placeholder
        field.borderStyle = .roundedRect
        field.backgroundColor = PartyStyle.surface
        field.returnKeyType = .done
        field.delegate = self
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    private func updateWhen() {
        let startsNow = whenControl.selectedSegmentIndex == 0
        dateRow.isHidden = startsNow
        submitButton.configuration?.title = startsNow ? "Start Party" : "Schedule Party"
    }

    private func openAlbumPicker() {
        let picker = AlbumPickerViewController(style: .insetGrouped)
        picker.onPick = { [weak self] album, tracks in
            self?.selectAlbum(album, tracks: tracks)
        }
        navigationController?.pushViewController(picker, animated: true)
    }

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
                self?.coverView.contentMode = .scaleAspectFill
                self?.coverView.image = image
            }
        }
    }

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
                    PartyReminder.schedule(partyID: partyID, name: name, startAt: startAt)
                    self.showPartyAlert(title: "Party scheduled 🎉",
                                        message: "You have successfully scheduled your party!") {
                        self.navigationController?.popViewController(animated: true)
                    }
                }
            }
        }
    }

    private func replaceSelfWithRoom(partyID: String) {
        guard let nav = navigationController else { return }
        var controllers = nav.viewControllers
        controllers.removeLast()
        controllers.append(PartyRoomViewController(partyID: partyID))
        nav.setViewControllers(controllers, animated: true)
    }
}
