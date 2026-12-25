#if canImport(SwiftUI)
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(CoreImage)
import CoreImage
#endif

// Native SwiftUI screens for issue #19. Styling is deliberately plain
// system styling with the web app's teal as a provisional accent;
// MockPackerUIStyle (#18) replaces these constants when it lands.
// The app target owns navigation stacks and tabs; these are the
// screens inside the Group tab and the sheets it presents.

private enum Style {
    /// Web accent (--color-accent), provisional until UIStyle lands.
    static let accent = Color(red: 0.176, green: 0.471, blue: 0.471)
}

private struct ErrorBanner: View {
    let message: String
    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle")
            .foregroundStyle(.red)
            .accessibilityLabel("Error: \(message)")
    }
}

// MARK: - Group tab entry

@MainActor
public struct CollaborationGroupView: View {
    private let services: CollaborationServices
    private let tripID: String
    private let tripName: String
    private let myRole: TripRole
    private let currentUserID: String?
    @Environment(\.colorScheme) private var colorScheme
    @State private var groupModel: GroupModel
    @State private var showsCreate = false
    @State private var showsImport = false
    @State private var showsInvite = false

    public init(
        services: CollaborationServices, tripID: String, tripName: String,
        myRole: TripRole, currentUserID: String?
    ) {
        self.services = services
        self.tripID = tripID
        self.tripName = tripName
        self.myRole = myRole
        self.currentUserID = currentUserID
        _groupModel = State(initialValue: GroupModel(
            group: services.group, tripID: tripID, myRole: myRole))
    }

    public var body: some View {
        List {
            Section {
                NavigationLink {
                    MembersView(model: groupModel, services: services, tripID: tripID)
                } label: {
                    Label(
                        groupModel.members.isEmpty
                            ? "Travelers"
                            : "\(groupModel.joinedCount) of \(groupModel.members.count) joined",
                        systemImage: "person.2")
                }
                NavigationLink {
                    ChatView(model: ChatModel(
                        chat: services.chat, tripID: tripID,
                        myRole: myRole, currentUserID: currentUserID))
                } label: {
                    Label("Group chat", systemImage: "bubble.left.and.bubble.right")
                }
                if myRole.canOrganize {
                    Button {
                        showsInvite = true
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: "person.badge.plus")
                            Text("Invite a traveler")
                                .font(.body)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                    }
                }
            } header: {
                Text(tripName)
                    .foregroundStyle(Color.primary)
                    .textCase(nil)
            }
            Section {
                Button {
                    showsCreate = true
                } label: {
                    Label("Plan a trip", systemImage: "suitcase")
                }
                Button {
                    showsImport = true
                } label: {
                    Label("Create from a group chat", systemImage: "text.bubble")
                }
            } header: {
                Text("Start something")
                    .foregroundStyle(Color.primary)
                    .textCase(nil)
            }
            Section {
                Text("Your role: \(myRole.label) — \(myRole.blurb)")
                    .font(.footnote)
                    .foregroundStyle(Color.primary)
            }
        }
        .tint(colorScheme == .dark ? Color(red: 0.4, green: 0.82, blue: 0.82) : Color(red: 0.035, green: 0.35, blue: 0.35))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear.frame(height: 120).accessibilityHidden(true).allowsHitTesting(false)
        }
        .task { await groupModel.load() }
        .sheet(isPresented: $showsCreate) {
            NavigationStack {
                TripCreationView(model: TripCreationModel(trips: services.trips))
            }
        }
        .sheet(isPresented: $showsImport) {
            NavigationStack {
                ChatImportView(model: ChatImportModel(services: services))
            }
        }
        .sheet(isPresented: $showsInvite) {
            NavigationStack {
                InviteShareView(model: InviteModel(invites: services.invites, tripID: tripID))
            }
        }
    }
}

// MARK: - Members

@MainActor
public struct MembersView: View {
    @Bindable var model: GroupModel
    private let services: CollaborationServices
    private let tripID: String
    @State private var inviteTarget: TripMember?

    public init(model: GroupModel, services: CollaborationServices, tripID: String) {
        self.model = model
        self.services = services
        self.tripID = tripID
    }

    public var body: some View {
        List {
            if let error = model.errorMessage {
                ErrorBanner(message: error)
            }
            Section("Travelers (\(model.members.count))") {
                ForEach(model.members) { member in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(member.name)
                            Text(member.statusLabel)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if model.canOrganize, member.role != .owner {
                            if !member.joined {
                                Button("Invite link") { inviteTarget = member }
                                    .font(.caption)
                            }
                            Menu(member.role.label) {
                                ForEach(TripRole.invitable, id: \.self) { role in
                                    Button(role.label) {
                                        Task { await model.changeRole(of: member, to: role) }
                                    }
                                }
                            }
                            .accessibilityLabel("\(member.name) role")
                        }
                    }
                }
                .onDelete { offsets in
                    guard model.canOrganize else { return }
                    for index in offsets {
                        let member = model.members[index]
                        Task { await model.remove(member) }
                    }
                }
            }
        }
        .navigationTitle("Travelers")
        .overlay {
            if model.isLoading, model.members.isEmpty {
                ProgressView("Loading travelers")
            }
        }
        .task { await model.load() }
        .sheet(item: $inviteTarget) { member in
            NavigationStack {
                InviteShareView(
                    model: InviteModel(invites: services.invites, tripID: tripID),
                    existingMember: member)
            }
        }
    }
}

// MARK: - Invite share / redeem

@MainActor
public struct InviteShareView: View {
    @Bindable var model: InviteModel
    private let existingMember: TripMember?
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    public init(model: InviteModel, existingMember: TripMember? = nil) {
        self.model = model
        self.existingMember = existingMember
    }

    public var body: some View {
        Form {
            if let invite = model.invite, let url = model.inviteURL {
                Section {
                    Text("Share this link with \(invite.memberName) — opening it after signing in joins them to the trip. Anyone with the link can use it once, so send it directly to them.")
                    Text(url.absoluteString)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                    ShareLink(item: url) {
                        Label("Share invitation", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        copy(url.absoluteString)
                    } label: {
                        Label(copied ? "Copied" : "Copy link",
                              systemImage: copied ? "checkmark" : "doc.on.doc")
                    }
                    if let qr = QRCodeImage.make(url.absoluteString) {
                        qr
                            .resizable()
                            .interpolation(.none)
                            .scaledToFit()
                            .frame(width: 180, height: 180)
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel("QR code for the invitation link for \(invite.memberName)")
                    }
                    if let expires = invite.expiresAt {
                        Text("This link expires \(expires.formatted(date: .abbreviated, time: .omitted)).")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Section {
                    Button("Done") { dismiss() }
                }
            } else if let existingMember {
                Section {
                    Text("Get a fresh invitation link for \(existingMember.name).")
                    if let error = model.errorMessage {
                        ErrorBanner(message: error)
                    }
                    Button(model.isWorking ? "Getting link…" : "Get invitation link") {
                        Task { await model.requestInvite(for: existingMember) }
                    }
                    .disabled(model.isWorking)
                }
            } else {
                Section("Invite a traveler") {
                    TextField("Name", text: $model.name)
                        .textContentType(.name)
                    TextField("Email (optional)", text: $model.email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .autocorrectionDisabled()
                    Picker("Role", selection: $model.role) {
                        ForEach(TripRole.invitable, id: \.self) { role in
                            Text(role.label).tag(role)
                        }
                    }
                    Text(model.role.blurb)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if let error = model.errorMessage {
                        ErrorBanner(message: error)
                    }
                    Button(model.isWorking ? "Creating link…" : "Create invitation link") {
                        Task { await model.requestInvite() }
                    }
                    .disabled(model.isWorking
                        || model.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .navigationTitle("Invite")
        .tint(Style.accent)
    }

    private func copy(_ text: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        copied = true
        #endif
    }
}

/// QR codes are generated on-device. The web app's third-party QR
/// image service must not be used here: it would hand the invitation
/// link to another company.
enum QRCodeImage {
    @MainActor
    static func make(_ text: String) -> Image? {
        #if canImport(UIKit)
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cgImage = CIContext().createCGImage(scaled, from: scaled.extent)
        else { return nil }
        return Image(uiImage: UIImage(cgImage: cgImage))
        #else
        return nil
        #endif
    }
}

@MainActor
public struct RedeemInviteView: View {
    @Bindable var model: RedeemInviteModel

    public init(model: RedeemInviteModel) {
        self.model = model
    }

    public var body: some View {
        Form {
            switch model.phase {
            case .waitingForSignIn:
                Section {
                    Label("You have a trip invitation", systemImage: "envelope.open")
                    Text("Sign in to join the trip. We'll keep the invitation ready while you do.")
                        .foregroundStyle(.secondary)
                    Button("Discard invitation", role: .destructive) {
                        model.discardPending()
                    }
                }
            case .joined(let trip):
                Section {
                    Label("Welcome aboard — you joined \(trip.name)!", systemImage: "checkmark.circle")
                        .foregroundStyle(Style.accent)
                }
            case .enterCode:
                Section {
                    Text("Enter the invitation code from your trip organizer to join the group.")
                        .foregroundStyle(.secondary)
                    TextField("Invitation code", text: $model.codeText)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    if let error = model.errorMessage {
                        ErrorBanner(message: error)
                    }
                    Button(model.isWorking ? "Joining…" : "Join trip") {
                        Task { await model.redeem() }
                    }
                    .accessibilityIdentifier("invite.redeem")
                    .disabled(model.isWorking
                        || model.codeText.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .navigationTitle("Join a trip")
        .tint(Style.accent)
    }
}

// MARK: - Trip creation (five steps)

@MainActor
public struct TripCreationView: View {
    @Bindable var model: TripCreationModel
    @Environment(\.dismiss) private var dismiss

    public init(model: TripCreationModel) {
        self.model = model
    }

    private static let activityOptions: [ActivityDraft] = [
        ActivityDraft(label: "Beach day", kind: "beach"),
        ActivityDraft(label: "Hiking", kind: "hiking"),
        ActivityDraft(label: "Sightseeing", kind: "sightseeing"),
        ActivityDraft(label: "Formal dinner", kind: "formal_dinner"),
        ActivityDraft(label: "Wedding", kind: "wedding"),
        ActivityDraft(label: "Concert", kind: "concert"),
        ActivityDraft(label: "Skiing", kind: "skiing"),
        ActivityDraft(label: "Shopping", kind: "shopping"),
    ]

    public var body: some View {
        Form {
            if let created = model.created {
                Section {
                    Label("Trip created — your packing list is ready!",
                          systemImage: "checkmark.circle")
                        .foregroundStyle(Style.accent)
                    Text(created.name)
                    Button("Done") { dismiss() }
                }
            } else {
                Section {
                    Text("Plan a Trip · Step \(model.step + 1) of \(TripDraft.stepTitles.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ProgressView(
                        value: Double(model.step + 1),
                        total: Double(TripDraft.stepTitles.count))
                        .tint(Style.accent)
                        .accessibilityLabel(
                            "Step \(model.step + 1) of \(TripDraft.stepTitles.count): \(model.stepTitle)")
                }
                stepContent
                if let error = model.errorMessage {
                    Section { ErrorBanner(message: error) }
                }
                Section {
                    HStack {
                        if model.step > 0 {
                            Button("Back") { model.back() }
                                .disabled(model.isWorking)
                        }
                        Spacer()
                        if model.isLastStep {
                            Button(model.isWorking ? "Creating…" : "Create trip") {
                                Task { await model.submit() }
                            }
                            .disabled(model.isWorking)
                        } else {
                            Button("Continue") { model.next() }
                        }
                    }
                }
            }
        }
        .navigationTitle(model.stepTitle)
        .tint(Style.accent)
    }

    @ViewBuilder
    private var stepContent: some View {
        switch model.step {
        case 0:
            Section("Basics") {
                TextField("Trip name", text: $model.draft.name)
                Picker("Trip type", selection: $model.draft.kind) {
                    ForEach(TripKind.allCases, id: \.self) { kind in
                        Text(kind.label).tag(kind)
                    }
                }
                TextField("Departing from (optional)", text: $model.draft.departLocation)
                DatePicker("Departure", selection: dateBinding(\.startDate),
                           displayedComponents: .date)
                DatePicker("Return", selection: dateBinding(\.endDate),
                           displayedComponents: .date)
                Picker("Transport", selection: $model.draft.transport) {
                    Text("Flight").tag("flight")
                    Text("Drive").tag("drive")
                    Text("Train").tag("train")
                    Text("Other").tag("other")
                }
                Picker("Lodging", selection: $model.draft.lodgingType) {
                    Text("Hotel").tag("hotel")
                    Text("Rental").tag("rental")
                    Text("Staying with friends").tag("friends")
                    Text("Other").tag("other")
                }
                Toggle("Laundry available", isOn: $model.draft.laundryAvailable)
            }
        case 1:
            Section("Destination") {
                TextField("City", text: $model.draft.city)
                TextField("State / region (optional)", text: $model.draft.region)
                TextField("Country", text: $model.draft.country)
                TextField("Lodging name (optional)", text: $model.draft.lodgingName)
                TextField("Address (optional)", text: $model.draft.address)
                TextField("Notes (optional)", text: $model.draft.notes, axis: .vertical)
            }
        case 2:
            Section("Travelers") {
                ForEach($model.draft.travelers) { $traveler in
                    VStack(alignment: .leading) {
                        TextField("Name", text: $traveler.name)
                        TextField("Email (optional)", text: $traveler.email)
                            .keyboardType(.emailAddress)
                            .autocorrectionDisabled()
                        Picker("Role", selection: $traveler.role) {
                            ForEach(TripRole.invitable, id: \.self) { role in
                                Text(role.label).tag(role)
                            }
                        }
                    }
                }
                .onDelete { model.removeTravelers(at: $0) }
                Button("Add traveler") { model.addTraveler() }
                Text("Travelers you add get an invitation link from the Group tab.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        case 3:
            Section("Activities") {
                ForEach(Self.activityOptions) { activity in
                    Button {
                        model.toggleActivity(activity)
                    } label: {
                        HStack {
                            Text(activity.label)
                                .foregroundStyle(.primary)
                            Spacer()
                            if model.isActivitySelected(activity) {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Style.accent)
                            }
                        }
                    }
                    .accessibilityAddTraits(
                        model.isActivitySelected(activity) ? [.isSelected] : [])
                }
            }
        default:
            Section("Review") {
                LabeledContent("Trip", value: model.draft.name)
                LabeledContent("Destination", value: model.draft.city)
                if let start = model.draft.startDate, let end = model.draft.endDate {
                    LabeledContent(
                        "Dates",
                        value: "\(start.formatted(date: .abbreviated, time: .omitted)) – \(end.formatted(date: .abbreviated, time: .omitted))")
                }
                LabeledContent("Travelers", value: "\(model.draft.travelers.count)")
                LabeledContent("Activities", value: "\(model.draft.activities.count)")
            }
        }
    }

    private func dateBinding(_ keyPath: WritableKeyPath<TripDraft, Date?>) -> Binding<Date> {
        Binding(
            get: { model.draft[keyPath: keyPath] ?? Date() },
            set: { model.draft[keyPath: keyPath] = $0 })
    }
}

// MARK: - Chat import

@MainActor
public struct ChatImportView: View {
    @Bindable var model: ChatImportModel
    @Environment(\.dismiss) private var dismiss

    public init(model: ChatImportModel) {
        self.model = model
    }

    public var body: some View {
        Form {
            switch model.phase {
            case .paste:
                Section {
                    Text("Paste a group chat and we'll guess the trip from it. You'll check everything before anything is created.")
                        .foregroundStyle(.secondary)
                    TextField("Paste the chat here", text: $model.rawText, axis: .vertical)
                        .lineLimit(8...16)
                        .autocorrectionDisabled()
                    Button("Use the example chat") {
                        model.rawText = HeuristicChatImportParser.exampleChatText
                    }
                    .font(.footnote)
                    if let error = model.errorMessage {
                        ErrorBanner(message: error)
                    }
                    Button("Preview trip") { model.parseAndContinue() }
                        .disabled(!model.canParse)
                }
            case .preview:
                Section("Check our guesses") {
                    TextField("Trip name", text: $model.draft.name)
                    TextField("City", text: $model.draft.city)
                    DatePicker("Departure", selection: dateBinding(\.startDate),
                               displayedComponents: .date)
                    DatePicker("Return", selection: dateBinding(\.endDate),
                               displayedComponents: .date)
                }
                Section("Travelers we spotted") {
                    ForEach($model.draft.travelers) { $traveler in
                        TextField("Name", text: $traveler.name)
                    }
                    .onDelete { model.draft.travelers.remove(atOffsets: $0) }
                    if model.draft.travelers.isEmpty {
                        Text("No names spotted — you can invite people after creating the trip.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                if !model.draft.activities.isEmpty {
                    Section("Activities we spotted") {
                        ForEach(model.draft.activities) { activity in
                            Text(activity.label)
                        }
                    }
                }
                Section {
                    Text("The pasted chat becomes the trip's chat history, marked as imported. Only paste a chat you're part of and happy to share with the trip.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if let error = model.errorMessage {
                        ErrorBanner(message: error)
                    }
                    Button(model.isWorking ? "Creating…" : "Create trip") {
                        Task { await model.create() }
                    }
                    .disabled(!model.canCreate || model.isWorking)
                    Button("Back to paste") { model.backToPaste() }
                }
            case .created(let trip, let seed):
                Section {
                    Label("\(trip.name) is created!", systemImage: "checkmark.circle")
                        .foregroundStyle(Style.accent)
                    switch seed {
                    case .seeded(let count, let truncated):
                        Text(truncated
                            ? "Imported the newest \(count) chat lines as history."
                            : "Imported \(count) chat lines as history.")
                    case .failed(let message):
                        ErrorBanner(
                            message: "The trip was created, but the chat history couldn't be imported: \(message)")
                    case .notAttempted:
                        EmptyView()
                    }
                    Button("Done") { dismiss() }
                }
            }
        }
        .navigationTitle("Create from a chat")
        .tint(Style.accent)
    }

    private func dateBinding(_ keyPath: WritableKeyPath<TripDraft, Date?>) -> Binding<Date> {
        Binding(
            get: { model.draft[keyPath: keyPath] ?? Date() },
            set: { model.draft[keyPath: keyPath] = $0 })
    }
}

// MARK: - Group chat

@MainActor
public struct ChatView: View {
    @Bindable var model: ChatModel
    @Environment(\.scenePhase) private var scenePhase

    public init(model: ChatModel) {
        self.model = model
    }

    public var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        if model.hasEarlier {
                            Button(model.isLoadingEarlier ? "Loading…" : "Load earlier messages") {
                                Task { await model.loadEarlier() }
                            }
                            .font(.footnote)
                            .frame(maxWidth: .infinity)
                            .disabled(model.isLoadingEarlier)
                        }
                        if model.messages.isEmpty, !model.isLoading {
                            ContentUnavailableView(
                                "No messages yet", systemImage: "bubble.left",
                                description: Text("Say hi to the group."))
                        }
                        ForEach(model.messages) { message in
                            bubble(message)
                                .id(message.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: model.messages.count) { _, _ in
                    if let last = model.messages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }
            if let error = model.errorMessage {
                ErrorBanner(message: error)
                    .font(.footnote)
                    .padding(.horizontal)
            }
            composer
        }
        .navigationTitle("Group chat")
        .tint(Style.accent)
        .task { await model.refresh() }
        .onChange(of: scenePhase) { _, phase in
            // Foreground sync: pick up what arrived while away.
            if phase == .active {
                Task { await model.refresh() }
            }
        }
    }

    @ViewBuilder
    private func bubble(_ message: ChatMessage) -> some View {
        switch message.origin {
        case .system:
            Text(message.body)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.quaternary, in: Capsule())
                .frame(maxWidth: .infinity)
                .accessibilityLabel("Trip update: \(message.body)")
        case .authenticated, .imported:
            let mine = model.isMine(message)
            VStack(alignment: mine ? .trailing : .leading, spacing: 2) {
                if !mine {
                    HStack(spacing: 6) {
                        Text(message.authorName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        if message.origin == .imported {
                            Text("Imported")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.quaternary, in: Capsule())
                        }
                    }
                }
                Text(message.body)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        mine ? Style.accent : Color.secondary.opacity(0.15),
                        in: RoundedRectangle(cornerRadius: 16))
                    .foregroundStyle(mine ? .white : .primary)
            }
            .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                message.origin == .imported
                    ? "Imported message from \(message.authorName): \(message.body)"
                    : "\(mine ? "You" : message.authorName): \(message.body)")
        }
    }

    @ViewBuilder
    private var composer: some View {
        if model.canPost {
            HStack {
                TextField("Message the group", text: $model.draft, axis: .vertical)
                    .lineLimit(1...4)
                    .textFieldStyle(.roundedBorder)
                Button {
                    Task { await model.send() }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                }
                .disabled(model.isSending || model.draft.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityLabel("Send message")
            }
            .padding()
        } else {
            Text("Viewers can read the chat but can't post.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding()
        }
    }
}

// MARK: - Previews (fictional fixtures only)

#Preview("Group") {
    NavigationStack {
        CollaborationGroupView(
            services: MockCollaborationServices().services,
            tripID: "trip-lisbon", tripName: "Lisbon Getaway",
            myRole: .owner, currentUserID: "user-maya")
    }
}

#Preview("Chat") {
    NavigationStack {
        ChatView(model: ChatModel(
            chat: MockCollaborationServices(), tripID: "trip-lisbon",
            myRole: .traveler, currentUserID: "user-jon"))
    }
}

#Preview("Chat as viewer") {
    NavigationStack {
        ChatView(model: ChatModel(
            chat: MockCollaborationServices(), tripID: "trip-lisbon",
            myRole: .viewer, currentUserID: "user-sam"))
    }
}

#Preview("Create trip") {
    NavigationStack {
        TripCreationView(model: TripCreationModel(trips: MockCollaborationServices()))
    }
}

#Preview("Import chat") {
    NavigationStack {
        ChatImportView(model: ChatImportModel(services: MockCollaborationServices().services))
    }
}

#Preview("Join") {
    NavigationStack {
        RedeemInviteView(model: RedeemInviteModel(invites: MockCollaborationServices()))
    }
}
#endif
