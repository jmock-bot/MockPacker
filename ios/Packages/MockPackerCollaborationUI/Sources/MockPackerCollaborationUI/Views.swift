#if canImport(SwiftUI)
import MockPackerCore
import MockPackerUIStyle
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(CoreImage)
import CoreImage
#endif

// Native SwiftUI screens for issue #19. Visual tokens come from
// MockPackerUIStyle so Group and chat match Home, Trips, and Packing.
// The app target owns navigation stacks and tabs; these are the
// screens inside the Group tab and the sheets it presents.

private struct ErrorBanner: View {
    let message: String
    var body: some View {
        MPWarningBanner(message, tone: .danger, systemImage: "exclamationmark.triangle")
            .accessibilityLabel("Error: \(message)")
    }
}

private extension View {
    func collaborationChrome() -> some View {
        self
            .tint(MPColors.accent)
            .scrollContentBackground(.hidden)
            // Solid canvas, not the GeometryReader glow: UI tests hang when that
            // background sits behind a Form and the query walks the hierarchy.
            .background(MPColors.canvasBase.ignoresSafeArea())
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
        ScrollView {
            VStack(alignment: .leading, spacing: MPSpacing.planeGap) {
                Text(tripName)
                    .mpFont(.body, weight: .bold)
                    .foregroundStyle(MPColors.ink)
                    .accessibilityAddTraits(.isHeader)

                groupCard {
                    NavigationLink {
                        MembersView(model: groupModel, services: services, tripID: tripID)
                    } label: {
                        groupRow(
                            title: groupModel.members.isEmpty
                                ? "Travelers"
                                : "\(groupModel.joinedCount) of \(groupModel.members.count) joined",
                            systemImage: "person.2"
                        )
                    }
                    .buttonStyle(.plain)
                    NavigationLink {
                        GroupChatDestination(
                            chat: services.chat, tripID: tripID,
                            myRole: myRole, currentUserID: currentUserID)
                    } label: {
                        groupRow(title: "Group chat", systemImage: "bubble.left.and.bubble.right")
                    }
                    .buttonStyle(.plain)
                    if myRole.canOrganize {
                        Button {
                            showsInvite = true
                        } label: {
                            groupRow(title: "Invite a traveler", systemImage: "person.badge.plus")
                        }
                        .buttonStyle(.plain)
                    }
                }

                groupCard {
                    MPSectionHeader("Start something")
                    Button {
                        showsCreate = true
                    } label: {
                        groupRow(title: "Plan a trip", systemImage: "suitcase")
                    }
                    .buttonStyle(.plain)
                    Button {
                        showsImport = true
                    } label: {
                        groupRow(title: "Create from a group chat", systemImage: "text.bubble")
                    }
                    .buttonStyle(.plain)
                }

                Text("Your role: \(myRole.label) — \(myRole.blurb)")
                    .mpFont(.caption)
                    .foregroundStyle(MPColors.ink)
            }
            .padding(.horizontal, MPSpacing.gutter)
            .padding(.vertical, MPSpacing.md)
        }
        .mpCanvasBackground()
        .tint(MPColors.accent)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear.frame(height: 88).accessibilityHidden(true).allowsHitTesting(false)
        }
        .task { await groupModel.load() }
        .sheet(isPresented: $showsCreate) {
            GroupTripCreationSheet(services: services)
        }
        .sheet(isPresented: $showsImport) {
            GroupChatImportSheet(services: services)
        }
        .sheet(isPresented: $showsInvite) {
            GroupInviteSheet(services: services, tripID: tripID)
        }
    }

    private func groupCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: MPSpacing.sm) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(MPSpacing.lg)
        .background(MPColors.surface, in: RoundedRectangle(cornerRadius: MPRadius.lg, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: MPRadius.lg, style: .continuous)
                .strokeBorder(MPColors.border, lineWidth: 1)
        }
    }

    private func groupRow(title: String, systemImage: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: MPSpacing.sm) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(MPColors.accent)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(title)
                .font(.body.weight(.medium))
                .foregroundStyle(MPColors.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(MPColors.inkSoft)
                .accessibilityHidden(true)
        }
        .frame(minHeight: MPSpacing.minTouchTarget)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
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
                                .foregroundStyle(MPColors.inkSoft)
                        }
                        Spacer()
                        if model.canOrganize, member.role != .owner {
                            if !member.joined {
                                Button("Invite link") { inviteTarget = member }
                                    .font(.caption)
                                    .buttonStyle(.borderless)
                            }
                            Menu(member.role.label) {
                                ForEach(TripRole.invitable, id: \.self) { role in
                                    Button(role.label) {
                                        Task { await model.changeRole(of: member, to: role) }
                                    }
                                }
                            }
                            .buttonStyle(.borderless)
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
        .collaborationChrome()
        .overlay {
            if model.isLoading, model.members.isEmpty {
                ProgressView("Loading travelers")
            }
        }
        .task { await model.load() }
        .sheet(item: $inviteTarget) { member in
            GroupInviteSheet(services: services, tripID: tripID, existingMember: member)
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
                            .foregroundStyle(MPColors.inkSoft)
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
                        .foregroundStyle(MPColors.inkSoft)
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
        .collaborationChrome()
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
                        .foregroundStyle(MPColors.inkSoft)
                    Button("Discard invitation", role: .destructive) {
                        model.discardPending()
                    }
                }
            case .joined(let trip):
                Section {
                    Label("Welcome aboard — you joined \(trip.name)!", systemImage: "checkmark.circle")
                        .foregroundStyle(MPColors.accent)
                }
            case .enterCode:
                Section {
                    Text("Enter the invitation code from your trip organizer to join the group.")
                        .foregroundStyle(MPColors.inkSoft)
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
        .collaborationChrome()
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
                        .foregroundStyle(MPColors.accent)
                    Text(created.name)
                    Button("Done") { dismiss() }
                }
            } else {
                Section {
                    Text("Plan a Trip · Step \(model.step + 1) of \(TripDraft.stepTitles.count)")
                        .font(.caption)
                        .foregroundStyle(MPColors.inkSoft)
                    ProgressView(
                        value: Double(model.step + 1),
                        total: Double(TripDraft.stepTitles.count))
                        .tint(MPColors.accent)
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
                                .buttonStyle(.borderless)
                        }
                        Spacer()
                        if model.isLastStep {
                            Button(model.isWorking ? "Creating…" : "Create trip") {
                                Task { await model.submit() }
                            }
                            .disabled(model.isWorking)
                            .buttonStyle(.borderless)
                        } else {
                            Button("Continue") { model.next() }
                                .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
        .navigationTitle(model.stepTitle)
        .collaborationChrome()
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
                    ForEach(Catalog.TRANSPORTS, id: \.self) { value in
                        Text(CollaborationSheetDefaults.transportLabel(value)).tag(value)
                    }
                }
                .accessibilityIdentifier("trip.transport")
                Picker("Lodging", selection: $model.draft.lodgingType) {
                    ForEach(Catalog.LODGING_TYPES, id: \.self) { value in
                        Text(CollaborationSheetDefaults.lodgingLabel(value)).tag(value)
                    }
                }
                .accessibilityIdentifier("trip.lodging")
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
                    .foregroundStyle(MPColors.inkSoft)
            }
        case 3:
            Section("Activities") {
                ForEach(Self.activityOptions) { activity in
                    Button {
                        model.toggleActivity(activity)
                    } label: {
                        HStack {
                            Text(activity.label)
                                .foregroundStyle(MPColors.ink)
                            Spacer()
                            if model.isActivitySelected(activity) {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(MPColors.accent)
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
                        .foregroundStyle(MPColors.inkSoft)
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
                    importDateRow("Departure", keyPath: \.startDate)
                    importDateRow("Return", keyPath: \.endDate)
                }
                Section("Travelers we spotted") {
                    ForEach($model.draft.travelers) { $traveler in
                        TextField("Name", text: $traveler.name)
                    }
                    .onDelete { model.draft.travelers.remove(atOffsets: $0) }
                    if model.draft.travelers.isEmpty {
                        Text("No names spotted — you can invite people after creating the trip.")
                            .font(.footnote)
                            .foregroundStyle(MPColors.inkSoft)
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
                        .foregroundStyle(MPColors.inkSoft)
                    if let error = model.errorMessage {
                        ErrorBanner(message: error)
                    } else if let reason = model.createBlockedReason {
                        Text(reason)
                            .font(.footnote)
                            .foregroundStyle(MPColors.inkSoft)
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
                        .foregroundStyle(MPColors.accent)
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
        .collaborationChrome()
    }

    /// Missing import dates stay unset. A picker that already shows today
    /// would look chosen and might not save if the person leaves today.
    @ViewBuilder
    private func importDateRow(_ title: String, keyPath: WritableKeyPath<TripDraft, Date?>) -> some View {
        if model.draft[keyPath: keyPath] != nil {
            DatePicker(title, selection: dateBinding(keyPath), displayedComponents: .date)
        } else {
            LabeledContent(title) {
                Button("Choose date") {
                    model.draft[keyPath: keyPath] = Date()
                }
                .buttonStyle(.borderless)
            }
        }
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
        .mpCanvasBackground()
        .tint(MPColors.accent)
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
                .mpFont(.caption, weight: .semibold)
                .foregroundStyle(MPColors.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(MPColors.surfaceAlt, in: Capsule())
                .frame(maxWidth: .infinity)
                .accessibilityLabel("Trip update: \(message.body)")
        case .authenticated, .imported:
            let mine = model.isMine(message)
            VStack(alignment: mine ? .trailing : .leading, spacing: 2) {
                if !mine {
                    HStack(spacing: 6) {
                        Text(message.authorName)
                            .mpFont(.caption, weight: .semibold)
                            .foregroundStyle(MPColors.inkSoft)
                        if message.origin == .imported {
                            MPChip("Imported")
                        }
                    }
                }
                Text(message.body)
                    .mpFont(.body)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        mine ? MPColors.accent : MPColors.surface,
                        in: RoundedRectangle(cornerRadius: MPRadius.md, style: .continuous))
                    .overlay {
                        if !mine {
                            RoundedRectangle(cornerRadius: MPRadius.md, style: .continuous)
                                .strokeBorder(MPColors.border, lineWidth: 1)
                        }
                    }
                    .foregroundStyle(mine ? MPColors.onAccent : MPColors.ink)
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
                    .mpFont(.body)
                    .padding(.horizontal, 12)
                    .frame(minHeight: MPSpacing.minTouchTarget)
                    .background(MPColors.surface, in: RoundedRectangle(cornerRadius: MPRadius.md, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: MPRadius.md, style: .continuous)
                            .strokeBorder(MPColors.borderControl, lineWidth: 1)
                    }
                Button {
                    Task { await model.send() }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(MPColors.accent)
                        .frame(width: MPSpacing.minTouchTarget, height: MPSpacing.minTouchTarget)
                }
                .disabled(model.isSending || model.draft.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityLabel("Send message")
            }
            .padding()
        } else {
            Text("Viewers can read the chat but can't post.")
                .mpFont(.caption)
                .foregroundStyle(MPColors.inkSoft)
                .padding()
        }
    }
}

// MARK: - Group tab sheets
// Each sheet keeps its screen's model in `@State`, so a refresh behind it
// can't reset a form. Matches the app-owned sheets in TripSheets.swift.

@MainActor
private struct GroupTripCreationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: TripCreationModel

    init(services: CollaborationServices) {
        _model = State(initialValue: CollaborationSheetDefaults.tripCreationModel(trips: services.trips))
    }

    var body: some View {
        NavigationStack {
            TripCreationView(model: model)
                // Back and Continue share a row. With the default style, a tap on one presses both.
                .buttonStyle(.borderless)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if model.created == nil {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { dismiss() }.disabled(model.isWorking)
                        }
                    }
                }
        }
        .interactiveDismissDisabled()
    }
}

@MainActor
private struct GroupChatImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: ChatImportModel

    init(services: CollaborationServices) {
        _model = State(initialValue: ChatImportModel(services: services))
    }

    var body: some View {
        NavigationStack {
            ChatImportView(model: model)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if !isCreated {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { dismiss() }.disabled(model.isWorking)
                        }
                    }
                }
        }
        .interactiveDismissDisabled()
    }

    private var isCreated: Bool {
        if case .created = model.phase { true } else { false }
    }
}

@MainActor
private struct GroupInviteSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: InviteModel
    private let existingMember: TripMember?

    init(services: CollaborationServices, tripID: String, existingMember: TripMember? = nil) {
        _model = State(initialValue: InviteModel(invites: services.invites, tripID: tripID))
        self.existingMember = existingMember
    }

    var body: some View {
        NavigationStack {
            InviteShareView(model: model, existingMember: existingMember)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }.disabled(model.isWorking)
                    }
                }
        }
        .interactiveDismissDisabled(model.isWorking)
    }
}

@MainActor
private struct GroupChatDestination: View {
    @State private var model: ChatModel

    init(chat: any ChatServicing, tripID: String, myRole: TripRole, currentUserID: String?) {
        _model = State(initialValue: ChatModel(
            chat: chat, tripID: tripID, myRole: myRole, currentUserID: currentUserID))
    }

    var body: some View {
        ChatView(model: model)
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
