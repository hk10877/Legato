//
//  StarsViewController.swift
//  Legato
//
//  Created by Niranjan Sharma on 10/21/26.
//

import UIKit

class StarsViewController: UITableViewController {

    // Top Rated album IDs: Blonde, SOS, Renaissance, GUTS, Un Verano Sin Ti
    let topRatedAlbumIDs = [1146195596, 1658650093, 1636789969, 1694767605, 1622045624]
    // My Ratings songs: Kill Bill, vampire, Blinding Lights, Anti-Hero
    let myRatingsSongIDs = [1658650488, 1694768031, 1499386265, 1649435022]
    // The albums those songs are on, in the same order
    let myRatingsAlbumIDs = [1658650093, 1694767605, 1499385848, 1649434996]

    override func viewDidLoad() {
        super.viewDidLoad()
    }

    // Top Rated rows open their album; My Ratings rows open the song
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard let indexPath = tableView.indexPathForSelectedRow else {
            return
        }
        let row = indexPath.row
        if segue.identifier == "showAlbum",
           let albumPage = segue.destination as? AlbumViewController,
           row < topRatedAlbumIDs.count {
            albumPage.albumID = topRatedAlbumIDs[row]
        } else if segue.identifier == "showNowPlaying",
                  let nowPlaying = segue.destination as? NowPlayingViewController,
                  row < myRatingsSongIDs.count {
            nowPlaying.songID = myRatingsSongIDs[row]
            nowPlaying.albumID = myRatingsAlbumIDs[row]
        }
    }
}
