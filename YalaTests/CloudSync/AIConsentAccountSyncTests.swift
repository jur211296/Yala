//
//  AIConsentAccountSyncTests.swift
//  YalaTests
//
//  YAL-861: el permiso de Yala IA viaja con la cuenta. Lo que fija: el «no» gana la primera vez y en los choques, lo que falta en el
//  teléfono no sube, y lo de una persona no llega a la cuenta de otra.
//

import Foundation
import Testing
@testable import Yala

@Suite("AIConsentAccountSync · el permiso de IA viaja con la cuenta")
struct AIConsentAccountSyncTests {
    private typealias Sync = AIConsentAccountSync

    // MARK: - Primera vez con la cuenta

    @Test func firstTime_accountIsEmpty_uploadsWhatThePhoneAnswered() {
        let plan = Sync.plan(local: [.chat: "true", .insights: "false"], agreed: nil, remote: [:])
        #expect(plan.write.isEmpty)
        #expect(plan.upload == [.chat: "true", .insights: "false"])
        #expect(plan.agreed == [.chat: "true", .insights: "false"])
    }

    @Test func firstTime_phoneNeverAnswered_takesTheAccountAnswer() {
        let plan = Sync.plan(local: [:], agreed: nil, remote: [.chat: "true", .cloudExplore: "accepted"])
        #expect(plan.write == [.chat: "true", .cloudExplore: "accepted"])
        #expect(plan.upload.isEmpty)
    }

    @Test(arguments: [("true", "false"), ("false", "true")])
    func firstTime_noWins(mine: String, theirs: String) {
        let plan = Sync.plan(local: [.chat: mine], agreed: nil, remote: [.chat: theirs])
        #expect(plan.agreed[.chat] == "false")
        #expect(plan.write[.chat] == (mine == "false" ? nil : "false"))
        #expect(plan.upload[.chat] == (theirs == "false" ? nil : "false"))
    }

    @Test func firstTime_newestTextVersionWins() {
        let plan = Sync.plan(local: [.insightsVersion: "2"], agreed: nil, remote: [.insightsVersion: "1", .captureVersion: "1"])
        #expect(plan.upload == [.insightsVersion: "2"])
        #expect(plan.write == [.captureVersion: "1"])
    }

    // MARK: - Después

    @Test func revokedOnTheWeb_turnsOffHere() {
        let plan = Sync.plan(local: [.chat: "true"], agreed: [.chat: "true"], remote: [.chat: "false"])
        #expect(plan.write == [.chat: "false"])
        #expect(plan.upload.isEmpty)
    }

    @Test func acceptedOnTheWeb_turnsOnHere() {
        let plan = Sync.plan(local: [.chat: "false"], agreed: [.chat: "false"], remote: [.chat: "true"])
        #expect(plan.write == [.chat: "true"])
    }

    @Test func revokedHere_goesUpFirst_andNothingElseDoes() {
        let agreed: Sync.Values = [.chat: "true", .cloudExplore: "accepted", .capture: "false"]
        let local: Sync.Values = [.chat: "false", .cloudExplore: "declined", .capture: "true"]
        #expect(Sync.revocations(local: local, agreed: agreed) == [.chat: "false", .cloudExplore: "declined"])
        #expect(Sync.revocations(local: local, agreed: nil).isEmpty)
        #expect(Sync.revocations(local: local, agreed: local).isEmpty)
    }

    @Test func acceptedHere_uploads_unlessTheWebSaidNoMeanwhile() {
        let quiet = Sync.plan(local: [.chat: "true"], agreed: [.chat: "false"], remote: [:])
        #expect(quiet.upload == [.chat: "true"])
        let clash = Sync.plan(local: [.capture: "true"], agreed: [:], remote: [.capture: "false"])
        #expect(clash.write == [.capture: "false"])
        #expect(clash.upload.isEmpty)
    }

    @Test func aRevocationStillWaitingToUpload_isNotUndoneByAnOlderYes() {
        let plan = Sync.plan(local: [.chat: "false"], agreed: [.chat: "false"], remote: [.chat: "true"], pending: [.chat])
        #expect(plan.write.isEmpty)
        #expect(plan.upload == [.chat: "false"])
    }

    @Test func missingHere_isNotARefusal() {
        let plan = Sync.plan(local: [:], agreed: [.chat: "true"], remote: [:])
        #expect(plan.write.isEmpty)
        #expect(plan.upload.isEmpty)
    }

    @Test func garbageFromTheAccount_isIgnored() {
        let plan = Sync.plan(local: [.chat: "true"], agreed: [.chat: "true"], remote: [.chat: "quizá", .insightsVersion: "x"])
        #expect(plan == Sync.Plan(agreed: [.chat: "true"]))
    }

    @Test func settled_doesNothing() {
        let same: Sync.Values = [.chat: "true", .cloudExplore: "accepted"]
        #expect(Sync.plan(local: same, agreed: same, remote: same) == Sync.Plan(agreed: same))
    }

    // MARK: - Teléfono

    @Test func readAndWrite_roundTrip_andTheUnansweredStaysAbsent() {
        let defaults = makeIsolatedDefaults(prefix: "ai-consent")
        #expect(Sync.read(defaults).isEmpty)
        let values: Sync.Values = [.chat: "false", .cloudExplore: "accepted", .capture: "true", .captureVersion: "1"]
        Sync.write(values, defaults)
        #expect(Sync.read(defaults) == values)
        #expect(defaults.bool(forKey: AppPreferences.Keys.aiDataConsentAccepted))
        #expect(YalaIACloudExploreConsentStore.read(defaults) == .accepted)
    }

    @Test func agreed_belongsToItsOwner() {
        let defaults = makeIsolatedDefaults(prefix: "ai-consent")
        Sync.remember([.chat: "true"], owner: "ana", defaults)
        #expect(Sync.agreed(owner: "ana", defaults) == [.chat: "true"])
        #expect(Sync.agreed(owner: "luis", defaults) == nil)
    }

    /// Los nombres son el contrato con la web, y no pueden estar en el canal que también escribe en iCloud.
    @Test func keys_areTheAppOnes_andStayOutOfTheICloudChannel() {
        #expect(Set(Sync.Key.allCases.map(\.rawValue)) == [
            AppPreferences.Keys.aiDataConsentAccepted, AppPreferences.Keys.aiDataConsentVersion,
            AppPreferences.Keys.aiChatConsentAccepted, AppPreferences.Keys.aiCloudExploreConsent,
            AppPreferences.Keys.aiInsightsConsentAccepted, AppPreferences.Keys.aiInsightsConsentVersion,
        ])
        for key in Sync.Key.allCases { #expect(PrefSyncKey(rawValue: key.rawValue) == nil) }
    }
}
