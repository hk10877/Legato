//
//  PartyRoomViewController.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import UIKit
import AVFoundation
import CoreMedia
import FirebaseFirestore

final class PartyRoomViewController: UIViewController {
    private let partyID: String
    private var party: ListeningParty?
    private var listenerCount = 0
    private var isHost: Bool { party?.hostUid == PartyService.shared.currentUid }

    private let player = AVPlayer()
    private var loadedTrackIndex: Int?
    private var isSeeking = false

    private var partyListener: ListenerRegistration?
    private var countListener: ListenerRegistration?
    private var tickTask: Task<Void, Never>?

    private let coverView = UIImageView()
    private let songLabel = UILabel()
    private let albumLabel = UILabel()
    private let hostLabel = UILabel()
    private let progressView = UIProgressView(progressViewStyle: .default)
    private let elapsedLabel = UILabel()
    private let durationLabel = UILabel()
    private let statusLabel = UILabel()
    private let playPauseButton = UIButton(type: .system)
    private let skipButton = UIButton(type: .system)
    private let endButton = UIButton(type: .system)
    private let hostControls = UIStackView()
    private let chatView = PartyChatView()

    init(partyID: String) {
        self.partyID = partyID
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Party Room"
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = PartyStyle.cream
        buildLayout()

        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)

        startListening()
        PartyService.shared.join(partyID: partyID)
        chatView.configure(partyID: partyID)

        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.tick()
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isMovingFromParent || navigationController == nil {
            leaveRoom()
        }
    }

    private func leaveRoom() {
        tickTask?.cancel()
        partyListener?.remove()
        countListener?.remove()
        chatView.stop()
        player.pause()
        player.replaceCurrentItem(with: nil)
        PartyService.shared.leave(partyID: partyID)
    }

    private func startListening() {
        partyListener = PartyService.shared.listenToParty(id: partyID) { [weak self] party in
            guard let self else { return }
            guard let party else {
                self.statusLabel.text = "This party no longer exists."
                return
            }
            let isFirstLoad = self.party == nil
            self.party = party
            if isFirstLoad { self.showPartyInfo(party) }
            self.tick()
        }
        countListener = PartyService.shared.listenToListenerCount(partyID: partyID) { [weak self] count in
            self?.listenerCount = count
            self?.updateHostLabel()
        }
    }

    private func showPartyInfo(_ party: ListeningParty) {
        title = party.name
        albumLabel.text = "\(party.albumTitle) · \(party.albumArtist)"
        hostControls.isHidden = !isHost
        updateHostLabel()
        if let url = party.artworkURL {
            Task { [weak self] in
                self?.coverView.image = await ImageLoader.shared.image(for: url)
            }
        }
    }

    private func updateHostLabel() {
        guard let party else { return }
        hostLabel.text = "Hosted by @\(party.hostName) · \(listenerCount) listening"
    }

    private func tick() {
        guard let party else { return }
        let phase = party.phase()

        switch phase {
        case .upcoming(let startsIn):
            player.pause()
            songLabel.text = party.albumTitle
            statusLabel.text = "Starts in \(PartyStyle.countdownString(seconds: startsIn))"
            showProgress(positionMs: 0, durationMs: 0)

        case .ended:
            player.pause()
            songLabel.text = party.albumTitle
            statusLabel.text = "This party has ended. Thanks for listening!"
            progressView.progress = 1

        case let .live(index, positionMs, isPlaying):
            let track = party.tracks[index]
            songLabel.text = "\(index + 1). \(track.title)"
            statusLabel.text = isPlaying ? "● Live" : "⏸ Paused by host"
            showProgress(positionMs: positionMs, durationMs: track.durationMs)
            sync(trackIndex: index, track: track, positionMs: positionMs, isPlaying: isPlaying)
        }
        updateHostControls(for: phase)
    }

    private func sync(trackIndex: Int, track: PartyTrack, positionMs: Int, isPlaying: Bool) {
        if loadedTrackIndex != trackIndex {
            loadedTrackIndex = trackIndex
            player.replaceCurrentItem(with: AVPlayerItem(url: track.previewURL))
        }

        let target = Double(positionMs) / 1000
        if let item = player.currentItem, item.status == .readyToPlay, !isSeeking {
            let current = player.currentTime().seconds
            if !current.isFinite || abs(current - target) > PartyConfig.maxDriftSeconds {
                isSeeking = true
                let time = CMTime(seconds: target, preferredTimescale: 600)
                Task { [weak self] in
                    _ = await self?.player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
                    self?.isSeeking = false
                }
            }
        }

        if isPlaying {
            if player.timeControlStatus == .paused { player.play() }
        } else {
            player.pause()
        }
    }

    private func showProgress(positionMs: Int, durationMs: Int) {
        progressView.progress = durationMs > 0 ? Float(positionMs) / Float(durationMs) : 0
        elapsedLabel.text = PartyStyle.timeString(ms: positionMs)
        durationLabel.text = PartyStyle.timeString(ms: durationMs)
    }

    private func updateHostControls(for phase: PartyPhase) {
        guard isHost else { return }
        switch phase {
        case .live(_, _, let isPlaying):
            [playPauseButton, skipButton, endButton].forEach { $0.isEnabled = true }
            playPauseButton.configuration?.image = UIImage(systemName: isPlaying ? "pause.fill" : "play.fill")
        case .upcoming:
            playPauseButton.isEnabled = false
            skipButton.isEnabled = false
            endButton.isEnabled = true
        case .ended:
            [playPauseButton, skipButton, endButton].forEach { $0.isEnabled = false }
        }
    }

    private func togglePlayback() {
        guard let party, case let .live(index, positionMs, isPlaying) = party.phase() else { return }
        let endsAt: Date
        if isPlaying {
            endsAt = Date().addingTimeInterval(PartyConfig.pausedListingHours * 3600)
        } else {
            endsAt = Date().addingTimeInterval(Double(party.remainingMs(from: index, positionMs: positionMs)) / 1000)
        }
        PartyService.shared.updatePlayback(partyID: partyID, isPlaying: !isPlaying,
                                           trackIndex: index, positionMs: positionMs, endsAt: endsAt)
    }

    private func skipTrack() {
        guard let party, case let .live(index, _, isPlaying) = party.phase() else { return }
        let next = index + 1
        guard next < party.tracks.count else {
            PartyService.shared.endParty(partyID: partyID, trackCount: party.tracks.count)
            return
        }
        let endsAt = isPlaying
            ? Date().addingTimeInterval(Double(party.remainingMs(from: next, positionMs: 0)) / 1000)
            : Date().addingTimeInterval(PartyConfig.pausedListingHours * 3600)
        PartyService.shared.updatePlayback(partyID: partyID, isPlaying: isPlaying,
                                           trackIndex: next, positionMs: 0, endsAt: endsAt)
    }

    private func confirmEndParty() {
        guard let party else { return }
        let alert = UIAlertController(title: "End this party?",
                                      message: "Everyone in the room will stop listening.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "End Party", style: .destructive) { [weak self] _ in
            guard let self else { return }
            PartyService.shared.endParty(partyID: self.partyID, trackCount: party.tracks.count)
        })
        present(alert, animated: true)
    }

    private func buildLayout() {
        coverView.contentMode = .scaleAspectFill
        coverView.clipsToBounds = true
        coverView.layer.cornerRadius = 12
        coverView.backgroundColor = PartyStyle.surface

        songLabel.font = .systemFont(ofSize: 20, weight: .bold)
        songLabel.textColor = PartyStyle.ink
        songLabel.numberOfLines = 2
        albumLabel.font = .preferredFont(forTextStyle: .subheadline)
        albumLabel.textColor = PartyStyle.muted
        albumLabel.numberOfLines = 2
        hostLabel.font = .preferredFont(forTextStyle: .footnote)
        hostLabel.textColor = PartyStyle.blue
        statusLabel.font = .preferredFont(forTextStyle: .subheadline)
        statusLabel.textColor = PartyStyle.ink

        let infoStack = UIStackView(arrangedSubviews: [songLabel, albumLabel, hostLabel])
        infoStack.axis = .vertical
        infoStack.spacing = 4

        let headerRow = UIStackView(arrangedSubviews: [coverView, infoStack])
        headerRow.spacing = 16
        headerRow.alignment = .center

        progressView.progressTintColor = PartyStyle.blue
        for label in [elapsedLabel, durationLabel] {
            label.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            label.textColor = PartyStyle.muted
        }
        durationLabel.textAlignment = .right
        let timeRow = UIStackView(arrangedSubviews: [elapsedLabel, durationLabel])
        timeRow.distribution = .fillEqually

        var playConfig = UIButton.Configuration.filled()
        playConfig.image = UIImage(systemName: "pause.fill")
        playConfig.baseBackgroundColor = PartyStyle.blue
        playConfig.baseForegroundColor = PartyStyle.onBlue
        playConfig.cornerStyle = .capsule
        playPauseButton.configuration = playConfig
        playPauseButton.addAction(UIAction { [weak self] _ in self?.togglePlayback() }, for: .touchUpInside)

        var skipConfig = UIButton.Configuration.tinted()
        skipConfig.image = UIImage(systemName: "forward.fill")
        skipConfig.baseForegroundColor = PartyStyle.blue
        skipConfig.cornerStyle = .capsule
        skipButton.configuration = skipConfig
        skipButton.addAction(UIAction { [weak self] _ in self?.skipTrack() }, for: .touchUpInside)

        var endConfig = UIButton.Configuration.plain()
        endConfig.title = "End Party"
        endConfig.baseForegroundColor = .systemRed
        endButton.configuration = endConfig
        endButton.addAction(UIAction { [weak self] _ in self?.confirmEndParty() }, for: .touchUpInside)

        hostControls.addArrangedSubview(playPauseButton)
        hostControls.addArrangedSubview(skipButton)
        hostControls.addArrangedSubview(endButton)
        hostControls.spacing = 12
        hostControls.distribution = .fillEqually
        hostControls.isHidden = true

        let topStack = UIStackView(arrangedSubviews: [headerRow, progressView, timeRow, statusLabel, hostControls])
        topStack.axis = .vertical
        topStack.spacing = 10
        topStack.setCustomSpacing(4, after: progressView)
        topStack.translatesAutoresizingMaskIntoConstraints = false
        chatView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(topStack)
        view.addSubview(chatView)

        NSLayoutConstraint.activate([
            coverView.widthAnchor.constraint(equalToConstant: 110),
            coverView.heightAnchor.constraint(equalToConstant: 110),

            topStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            topStack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            topStack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),

            chatView.topAnchor.constraint(equalTo: topStack.bottomAnchor, constant: 16),
            chatView.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            chatView.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            chatView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -8)
        ])
    }
}
