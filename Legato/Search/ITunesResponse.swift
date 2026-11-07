//
//  ITunesResponse.swift
//  Legato
//

import Foundation

// The list of results Apple sends back
struct ITunesResponse: Decodable {
    let results: [ITunesItem]
}
