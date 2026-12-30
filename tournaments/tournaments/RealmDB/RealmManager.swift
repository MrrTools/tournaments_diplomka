//
//  RealmManager.swift
//  tournaments
//
//  Created by Lukas Sarocky on 07.07.2024.
//

import Foundation
import RealmSwift

class RealmManager: ObservableObject {

    @Published var realm: Realm?
    static let shared = RealmManager()
    @Published var isInitialized = false

    private init() {
        Realm.Configuration.defaultConfiguration = Self.configuration()
    }

    /// Lokálna databáza bez synchronizácie.
    static func configuration() -> Realm.Configuration {
        Realm.Configuration(
            schemaVersion: 5,
            migrationBlock: { migration, oldVersion in
                guard oldVersion < 5 else { return }
                // Accounts were removed, so nothing of them stays on the device.
                migration.deleteData(forType: "AppUser")
                UserDefaults.standard.removeObject(forKey: "LoggedInUserEmail")
                migration.enumerateObjects(ofType: Tournament.className()) { _, tournament in
                    if tournament?["sport"] as? String == "F1" { tournament?["sport"] = "Racing" }
                }
            },
            deleteRealmIfMigrationNeeded: false
        )
    }

    @MainActor
    func initialize() async {
        do {
            // Inicializácia lokálnej Realm databázy
            let realmInstance = try await Realm()
            realm = realmInstance
            isInitialized = true
        } catch {
            print("Error initializing Realm: \(error)")
        }
    }

    static func safeWrite(_ realm: Realm?, operation: String, _ block: () throws -> Void) {
        guard let realm = realm else {
            print("❌ Realm write failed [\(operation)]: Realm instance is nil")
            return
        }

        do {
            try realm.write(block)
        } catch {
            print("❌ Realm write failed [\(operation)]: \(error.localizedDescription)")
        }
    }
}
