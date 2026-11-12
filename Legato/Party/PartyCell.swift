import UIKit

// One party row in the Listening Party list
final class PartyCell: UITableViewCell {
    static let reuseID = "PartyCell"

    // Connected to the party row in Party.storyboard
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var detailLabel: UILabel!
    @IBOutlet weak var calendarButton: UIButton!

    var onCalendarTapped: (() -> Void)?
    private var imageURL: URL?

    // Clear the old party before the row is reused
    override func prepareForReuse() {
        super.prepareForReuse()
        coverImageView.image = nil
        imageURL = nil
        onCalendarTapped = nil
    }

    // The calendar button. The party list decides what it does.
    @IBAction func calendarTapped(_ sender: Any) {
        onCalendarTapped?()
    }

    // Fill the row with one party's info
    func configure(with party: ListeningParty, showsCalendar: Bool) {
        titleLabel.text = party.name
        subtitleLabel.text = "\(party.albumTitle) · \(party.albumArtist)"

        switch party.phase() {
        case .upcoming:
            detailLabel.text = "@\(party.hostName) · \(party.startAt.formatted(date: .abbreviated, time: .shortened))"
        case .live(_, _, let isPlaying):
            detailLabel.text = isPlaying ? "● Live · Hosted by @\(party.hostName)" : "Paused · Hosted by @\(party.hostName)"
        case .ended:
            detailLabel.text = "Ended"
        }

        calendarButton.isHidden = !showsCalendar
        accessoryType = showsCalendar ? .none : .disclosureIndicator

        imageURL = party.artworkURL
        if let url = party.artworkURL {
            Task { [weak self] in
                let image = await ImageLoader.shared.image(for: url)
                guard let self, self.imageURL == url else { return }
                self.coverImageView.image = image
            }
        }
    }
}
