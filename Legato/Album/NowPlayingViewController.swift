//
//  NowPlayingViewController.swift
//  Legato
//

import UIKit
import AVFoundation

class NowPlayingViewController: UIViewController {

    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var albumStarsLabel: UILabel!
    @IBOutlet weak var albumAvgLabel: UILabel!
    @IBOutlet weak var timeSlider: UISlider!
    @IBOutlet weak var currentTimeLabel: UILabel!
    @IBOutlet weak var totalTimeLabel: UILabel!
    @IBOutlet weak var playPauseButton: UIButton!
    @IBOutlet weak var backButton: UIButton!
    @IBOutlet weak var forwardButton: UIButton!
    @IBOutlet weak var ratingView: StarRatingView!
    
    // Set by the page that opens this one
    var songID: Int?
    var albumID: Int?
    var songs: [Song] = []
    var currentIndex = 0
    var player: AVPlayer?
    var timer: Timer?
    var savedRating = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        // Lets the preview play even when the phone is on silent
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        // Hidden until real ratings exist
        albumStarsLabel.isHidden = true
        albumAvgLabel.isHidden = true
        // Apple previews are 30 seconds long; the slider jumps there when the user lets go
        timeSlider.minimumValue = 0
        timeSlider.maximumValue = 30
        timeSlider.value = 0
        timeSlider.isContinuous = false
        timeSlider.isEnabled = false
        currentTimeLabel.text = "0:00"
        totalTimeLabel.text = "0:30"
        subtitleLabel.text = ""
        playPauseButton.isEnabled = false
        backButton.isEnabled = false
        forwardButton.isEnabled = false
        ratingView.onFinish = { [weak self] newValue in
            self?.saveCurrentRating(newValue)
        }
        guard let songID = songID, let albumID = albumID else {
            titleLabel.text = "Couldn't load this song."
            return
        }
        titleLabel.text = "Loading…"
        // Loads the whole album so back and forward can move through its songs
        MusicSearchService.fetchAlbum(albumID: albumID) { _, songs in
            // Stops here if the user already left this page
            guard self.viewIfLoaded?.window != nil else {
                return
            }
            guard let index = songs.firstIndex(where: { $0.id == songID }) else {
                self.titleLabel.text = "Couldn't load this song."
                return
            }
            self.songs = songs
            self.showSong(at: index)
        }
    }

    // Pauses when the user switches tabs or leaves this page
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        player?.pause()
        updatePlayIcon(isPlaying: false)
    }

    // Fully stops only after going back, so tapping play still works after switching tabs
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isMovingFromParent {
            stopPlayer()
        }
    }

    // Shows one song from the album and starts its preview
    func showSong(at index: Int) {
        stopPlayer()
        currentIndex = index
        let song = songs[index]
        // Remembers this song for Recently Viewed on the Profile
        UserProfileService.saveRecentlyViewed(song: song)
        titleLabel.text = song.title
        subtitleLabel.text = "\(song.artist) · \(song.albumTitle)"
        timeSlider.value = 0
        currentTimeLabel.text = "0:00"
        backButton.isEnabled = index > 0
        forwardButton.isEnabled = index < songs.count - 1
        MusicSearchService.loadImage(url: song.artworkURL) { image in
            // Skips the cover if the user already moved to another song
            guard let image = image, self.currentIndex == index else {
                return
            }
            self.coverImageView.image = image
            self.coverImageView.contentMode = .scaleAspectFill
        }
        // clears the stars, then loads this song's saved rating
        ratingView.value = 0
        savedRating = 0
        ratingView.isEnabled = false
        RatingService.fetchMyRating(songId: song.id) { rating, failed in
            // skips the answer if the user already moved to another song
            guard self.currentIndex == index else {
                return
            }
            self.savedRating = rating ?? 0
            self.ratingView.value = rating ?? 0
            self.ratingView.isEnabled = !failed
        }
        guard let previewURL = song.previewURL else {
            currentTimeLabel.text = "No preview available"
            playPauseButton.isEnabled = false
            timeSlider.isEnabled = false
            updatePlayIcon(isPlaying: false)
            return
        }
        let newPlayer = AVPlayer(url: previewURL)
        player = newPlayer
        // Resets the play button when the preview finishes
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(previewEnded),
                                               name: AVPlayerItem.didPlayToEndTimeNotification,
                                               object: newPlayer.currentItem)
        // Updates the slider and time every half second
        timer = Timer.scheduledTimer(timeInterval: 0.5, target: self, selector: #selector(updateTime), userInfo: nil, repeats: true)
        newPlayer.play()
        playPauseButton.isEnabled = true
        timeSlider.isEnabled = true
        updatePlayIcon(isPlaying: true)
    }
    
    // Saves the rating for the song on screen, and goes back to the old one if the save fails
    func saveCurrentRating(_ newValue: Int?) {
        guard songs.indices.contains(currentIndex) else {
            return
        }
        let index = currentIndex
        ratingView.isEnabled = false
        RatingService.saveRating(song: songs[index], value: newValue) { success in
            // skips the answer if the user already moved to another song
            guard self.currentIndex == index else {
                return
            }
            if success {
                self.savedRating = newValue ?? 0
            } else {
                self.ratingView.value = self.savedRating
                let alert = UIAlertController(title: "Couldn't save your rating",
                                              message: "Check your connection and try again.",
                                              preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(alert, animated: true)
            }
            self.ratingView.isEnabled = true
        }
    }

    // Stops the current preview and its timer so two songs never play at once
    func stopPlayer() {
        player?.pause()
        player = nil
        timer?.invalidate()
        timer = nil
        NotificationCenter.default.removeObserver(self, name: AVPlayerItem.didPlayToEndTimeNotification, object: nil)
    }

    @objc func updateTime() {
        guard let player = player else {
            return
        }
        let seconds = player.currentTime().seconds
        currentTimeLabel.text = timeText(seconds)
        // Leaves the slider alone while the user is dragging it
        if !timeSlider.isTracking {
            timeSlider.value = Float(seconds)
        }
    }

    // Skips to the spot the user dragged the slider to
    @IBAction func sliderMoved(_ sender: UISlider) {
        let seconds = Double(sender.value)
        player?.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        currentTimeLabel.text = timeText(seconds)
    }

    // Rewinds to the start so tapping play again replays the preview
    @objc func previewEnded() {
        player?.seek(to: .zero)
        updatePlayIcon(isPlaying: false)
    }

    // Turns seconds into m:ss, for example 0:14
    func timeText(_ seconds: Double) -> String {
        guard seconds.isFinite else {
            return "0:00"
        }
        let wholeSeconds = Int(seconds)
        return String(format: "%d:%02d", wholeSeconds / 60, wholeSeconds % 60)
    }

    func updatePlayIcon(isPlaying: Bool) {
        let iconName = isPlaying ? "pause.circle.fill" : "play.circle.fill"
        playPauseButton.setImage(UIImage(systemName: iconName), for: .normal)
    }

    @IBAction func playPauseTapped(_ sender: Any) {
        guard let player = player else {
            return
        }
        // A rate of 0 means the player is paused
        if player.rate == 0 {
            player.play()
            updatePlayIcon(isPlaying: true)
        } else {
            player.pause()
            updatePlayIcon(isPlaying: false)
        }
    }

    @IBAction func backTapped(_ sender: Any) {
        if currentIndex > 0 {
            showSong(at: currentIndex - 1)
        }
    }

    @IBAction func forwardTapped(_ sender: Any) {
        if currentIndex < songs.count - 1 {
            showSong(at: currentIndex + 1)
        }
    }
}
