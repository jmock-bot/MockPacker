import Foundation
import MockPackerContracts
import Testing
@testable import MockPackerShell

private let alex = SignedInUser(id: UUID(), email: "alex@example.com")
private let sam = SignedInUser(id: UUID(), email: "sam@example.com")
private let invite = URL(string: "mockpacker-dev://join/0123456789abcdef0123456789abcdef")!
private let callback = URL(string: "mockpacker-dev://auth/callback?code=x")!
private let reset = URL(string: "mockpacker-dev://auth/reset?code=x")!

/// Answers every call with a fixed result.
private struct FakeAuth: AuthClient {
    var saved: Result<SignedInUser?, AuthError> = .success(nil)
    var signIn: Result<SignedInUser, AuthError> = .success(alex)
    var signUp = SignUpResult.confirmationEmailSent
    var signOut: Result<Void, AuthError> = .success(())

    func restoreSession() async throws -> SignedInUser? { try saved.get() }
    func signIn(email: String, password: String) async throws -> SignedInUser { try signIn.get() }
    func signIn(with provider: IdentityProvider) async throws -> SignedInUser { throw CancellationError() }
    func signUp(email: String, password: String, displayName: String) async throws -> SignUpResult { signUp }
    func sendMagicLink(to email: String) async throws {}
    func sendPasswordReset(to email: String) async throws {}
    func completeSignIn(from url: URL) async throws -> SignedInUser { try signIn.get() }
    func updatePassword(to password: String) async throws {}
    func signOut() async throws { try signOut.get() }
}

@MainActor
struct AppModelTests {
    private func model(_ auth: FakeAuth = FakeAuth()) async -> AppModel {
        let model = AppModel(auth: auth, urlScheme: "mockpacker-dev")
        await model.restoreSession()
        return model
    }

    @Test func restoresASavedSession() async {
        #expect(await model(FakeAuth(saved: .success(alex))).session == .signedIn(alex))
        #expect(await model().session == .signedOut)
    }

    @Test func aFailedRestoreIsAnErrorNotASignOut() async {
        #expect(await model(FakeAuth(saved: .failure(.offline))).session == .restoreFailed(message: AuthError.offline.message))
    }

    @Test func wrongPasswordExplainsItself() async {
        let model = await model(FakeAuth(signIn: .failure(.wrongEmailOrPassword)))
        await model.signIn(email: "a@example.com", password: "nope")
        #expect(model.session == .signedOut)
        #expect(model.errorMessage == AuthError.wrongEmailOrPassword.message)
        #expect(!model.isWorking)
    }

    @Test func anInvitationWaitsForSignIn() async {
        let model = await model()
        await model.open(invite)
        await model.signIn(email: "a@example.com", password: "password")
        #expect(model.session == .signedIn(alex))
        #expect(model.pendingInvite != nil)
    }

    @Test func signingOutClearsPersonalState() async {
        for result in [Result<Void, AuthError>.success(()), .failure(.offline)] {
            let model = await model(FakeAuth(saved: .success(alex), signOut: result))
            model.selectedTab = .group
            await model.open(invite)
            await model.signOut()
            #expect(model.session == .signedOut)
            #expect(model.pendingInvite == nil)
            #expect(model.selectedTab == .home)
        }
    }

    @Test func emailLinksSignIn() async {
        let model = await model()
        await model.open(callback)
        #expect(model.session == .signedIn(alex))
    }

    @Test func emailLinksNeverSwitchAccounts() async {
        let model = await model(FakeAuth(saved: .success(sam)))
        await model.open(callback)
        await model.open(reset)
        #expect(model.session == .signedIn(sam))
    }

    @Test func aLinkThatOpensTheAppWaitsForTheSavedSession() async {
        for (saved, expected) in [(sam, sam), (nil, alex)] as [(SignedInUser?, SignedInUser)] {
            let model = AppModel(auth: FakeAuth(saved: .success(saved)), urlScheme: "mockpacker-dev")
            await model.open(callback)
            #expect(model.session == .restoring)
            await model.restoreSession()
            #expect(model.session == .signedIn(expected))
        }
    }

    @Test func closingAProviderSheetIsNotAnError() async {
        let model = await model()
        await model.signIn(with: .google)
        #expect(model.session == .signedOut)
        #expect(model.errorMessage == nil)
    }

    @Test func thePreviewAccountSurvivesReturningToTheApp() async {
        let model = AppModel(auth: PreviewAuthClient(), urlScheme: "mockpacker-dev")
        await model.restoreSession()
        await model.signIn(with: .apple)
        await model.refreshSession()
        #expect(model.session == .signedIn(PreviewAuthClient.sampleUser))
        await model.signOut()
        await model.refreshSession()
        #expect(model.session == .signedOut)
    }

    @Test func expiredLinksShowAnError() async {
        let model = await model(FakeAuth(signIn: .failure(.linkExpired)))
        await model.open(callback)
        #expect(model.session == .signedOut)
        #expect(model.errorMessage == AuthError.linkExpired.message)
    }

    @Test func resetLinksRequireANewPassword() async {
        let model = await model()
        await model.open(reset)
        #expect(model.session == .choosingPassword(alex))
        await model.choosePassword("a new password")
        #expect(model.session == .signedIn(alex))
    }

    @Test func signUpAsksForConfirmation() async {
        let model = await model()
        await model.signUp(email: "a@example.com", password: "password", displayName: "A")
        #expect(model.session == .signedOut)
        #expect(model.noticeMessage != nil)
    }

    @Test func returningToTheAppKeepsTheSession() async {
        let model = await model(FakeAuth(saved: .success(alex)))
        await model.refreshSession()
        #expect(model.session == .signedIn(alex))
    }

    @Test func returningAfterTheSessionEndedSignsOut() async {
        let model = await model()
        await model.signIn(email: "a@example.com", password: "password")
        await model.refreshSession()
        #expect(model.session == .signedOut)
    }

    @Test func returningOfflineKeepsTheSession() async {
        let model = await model(FakeAuth(saved: .failure(.offline)))
        await model.signIn(email: "a@example.com", password: "password")
        await model.refreshSession()
        #expect(model.session == .signedIn(alex))
    }
}
