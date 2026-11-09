import UIKit

final class PartyCell: UITableViewCell {
    static let reuseID = "PartyCell"

    var onCalendarTapped: (() -> Void)?

    private let coverView = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let detailLabel = UILabel()
    private let calendarButton = UIButton(type: .system)
    private var imageURL: URL?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = PartyStyle.surface

        coverView.contentMode = .scaleAspectFill
        coverView.clipsToBounds = true
        coverView.layer.cornerRadius = 8
        coverView.backgroundColor = PartyStyle.cream

        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.textColor = PartyStyle.ink
        subtitleLabel.font = .preferredFont(forTextStyle: .subheadline)
        subtitleLabel.textColor = PartyStyle.muted
        detailLabel.font = .preferredFont(forTextStyle: .caption1)
        detailLabel.textColor = PartyStyle.blue

        calendarButton.setImage(UIImage(systemName: "calendar.badge.plus"), for: .normal)
        calendarButton.tintColor = PartyStyle.blue
        calendarButton.addAction(UIAction { [weak self] _ in self?.onCalendarTapped?() }, for: .touchUpInside)

        let textStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, detailLabel])
        textStack.axis = .vertical
        textStack.spacing = 2

        let row = UIStackView(arrangedSubviews: [coverView, textStack, calendarButton])
        row.spacing = 12
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)

        NSLayoutConstraint.activate([
            coverView.widthAnchor.constraint(equalToConstant: 56),
            coverView.heightAnchor.constraint(equalToConstant: 56),
            calendarButton.widthAnchor.constraint(equalToConstant: 44),
            row.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            row.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        coverView.image = nil
        imageURL = nil
        onCalendarTapped = nil
    }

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
                self.coverView.image = image
            }
        }
    }
}
