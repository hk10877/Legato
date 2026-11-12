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

// The Party Room screen
final class PartyRoomViewController: UIViewController {
    // Connected to views in Party.storyboard
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var songLabel: UILabel!
    @IBOutlet weak var albumLabel: UILabel!
    @IBOutlet weak var hostLabel: UILabel!
    @IBOutlet weak var progressView: UIProgressView!
    @IBOutlet weak var elapsedLabel: UILabel!
    @IBOutlet weak var durationLabel: UILabel!
    @IBOutlet weak var statusLabel: UILabel!
    @IBOutlet weak var playPauseButton: UIButton!
    @IBOutlet weak var skipButton: UIButton!
    @IBOutlet weak var endButton: UIButton!
    @IBOutlet weak var hostControls: UIStackView!
    @IBOutlet weak var chatView: PartyChatView!
    @IBOutlet weak var chatBottomConstraint: NSLayoutConstraint!

    // Set by the screen that opens the room
    var partyID = ""
    private var party: ListeningParty?
    private var listenerCount = 0
    private var isHost: Bool { party?.hostUid == PartyService.shared.currentUid }

    private let player = AVPlayer()
    private var loadedTrackIndex: Int?
    private var isSeeking = false

    private var partyListener: ListenerRegistration?
    private var countListener: ListenerRegistration?
    private var tickTask: Task<Void, Never>?

    // Set up the room, join the party and start the clock
    override func viewDidLoad() {
        super.viewDidLoad()
        // Keep the chat box just above the keyboard
        chatBottomConstraint.isActive = false
        chatView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -8).isActive = true
        // Use same-width numbers so the time doesn't jump around
        elapsedLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        durationLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)

        // Stop here if no party was passed in, or the app would crash
        guard !partyID.isEmpty else {
            statusLabel.text = "This party no longer exists."
            return
        }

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

    // Leave the party when you go back
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isMovingFromParent || navigationController == nil {
            leaveRoom()
        }
    }

    // Stop the music, the chat and the listener count
    private func leaveRoom() {
        tickTask?.cancel()
        partyListener?.remove()
        countListener?.remove()
        chatView.stop()
        player.pause()
        player.replaceCurrentItem(with: nil)
        PartyService.shared.leave(partyID: partyID)
    }

    // Keep the party info and listener count up to date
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

    // Show the party name, album and cover
    private func showPartyInfo(_ party: ListeningParty) {
        title = party.name
        albumLabel.text = "\(party.albumTitle) · \(party.albumArtist)"
        hostControls.isHidden = !isHost
        updateHostLabel()
        if let url = party.artworkURL {
            Task { [weak self] in
                self?.coverImageView.image = await ImageLoader.shared.image(for: url)
            }
        }
    }

    // Show the host and how many people are listening
    private func updateHostLabel() {
        guard let party else { return }
        hostLabel.text = "Hosted by @\(party.hostName) · \(listenerCount) listening"
    }

    // Runs twice a second to update the screen and the music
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

    // Keep the music at the same spot as everyone else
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

    // Update the progress bar and the times
    private func showProgress(positionMs: Int, durationMs: Int) {
        progressView.progress = durationMs > 0 ? Float(positionMs) / Float(durationMs) : 0
        elapsedLabel.text = PartyStyle.timeString(ms: positionMs)
        durationLabel.text = PartyStyle.timeString(ms: durationMs)
    }

    // Turn the host buttons on or off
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

    // Pause or play for everyone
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

    // Go to the next song, or end the party after the last one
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

    // Ask before ending the party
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

    // The play and pause button
    @IBAction func playPauseTapped(_ sender: Any) {
        togglePlayback()
    }

    // The skip button
    @IBAction func skipTapped(_ sender: Any) {
        skipTrack()
    }

    // The End Party button
    @IBAction func endTapped(_ sender: Any) {
        confirmEndParty()
    }
}
