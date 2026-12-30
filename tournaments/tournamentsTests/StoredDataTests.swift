//
//  StoredDataTests.swift
//  tournamentsTests
//
//  What the user already has on the device when the app is updated.
//

import RealmSwift
import XCTest
@testable import Tournament_Management

final class StoredDataTests: XCTestCase {
    func testEveryStoredTournamentIsListed() throws {
        let realm = try Realm(configuration: Realm.Configuration(inMemoryIdentifier: UUID().uuidString))
        RealmManager.shared.realm = realm
        try realm.write {
            for name in ["First", "Second"] {
                let tournament = Tournament()
                tournament.name = name
                realm.add(tournament)
            }
        }
        XCTAssertEqual(MainPageViewModel().tournaments.map { $0.name }.sorted(), ["First", "Second"])
    }

    func testOlderRacingTournamentsAreRenamed() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).realm")
        try autoreleasepool {
            let old = try Realm(configuration: Realm.Configuration(fileURL: file, schemaVersion: 4))
            try old.write {
                for sport in ["F1", "Tennis"] {
                    let tournament = Tournament()
                    tournament.sport = sport
                    old.add(tournament)
                }
            }
        }
        var configuration = RealmManager.configuration()
        configuration.fileURL = file
        let realm = try Realm(configuration: configuration)
        XCTAssertEqual(realm.objects(Tournament.self).map { $0.sport }.sorted(), ["Racing", "Tennis"])
    }
}
