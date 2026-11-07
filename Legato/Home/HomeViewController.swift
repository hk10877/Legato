//
//  HomeViewController.swift
//  Legato
//
//  Created by Niranjan Sharma on 10/21/26.
//

import UIKit

class HomeViewController: UITableViewController {

    // Apple album IDs for each row, top to bottom: SOS, GUTS, After Hours, Midnights, Blonde
    let albumIDs = [1658650093, 1694767605, 1499385848, 1649434996, 1146195596]

    override func viewDidLoad() {
        super.viewDidLoad()
    }

    // Opens the album for the tapped row
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard segue.identifier == "showAlbum",
              let albumPage = segue.destination as? AlbumViewController,
              let indexPath = tableView.indexPathForSelectedRow else {
            return
        }
        // Rows in the second section come after the 3 rows in the first section
        var position = indexPath.row
        if indexPath.section == 1 {
            position += tableView.numberOfRows(inSection: 0)
        }
        if position < albumIDs.count {
            albumPage.albumID = albumIDs[position]
        }
    }
}
