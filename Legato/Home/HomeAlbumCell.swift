//
//  HomeAlbumCell.swift
//  Legato
//

import UIKit

// One album row on Home
class HomeAlbumCell: UITableViewCell {

    // the views inside one album row
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var artistLabel: UILabel!
    @IBOutlet weak var starsLabel: UILabel!

    // the album this row is showing, used to stop a late cover going on the wrong row
    var albumID = 0
}
