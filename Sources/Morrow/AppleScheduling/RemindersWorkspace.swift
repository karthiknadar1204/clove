import Foundation
import Observation
import MorrowCore

@Observable
@MainActor
final class RemindersWorkspace {
    enum Activity: Equatable { case idle, loading, saving, completing(String) }
    private(set) var permission: ReminderPermission = .notDetermined
    private(set) var awaitingPermission = false
    private(set) var lists: [ReminderList] = []
    private(set) var items: [ReminderItem] = []
    private(set) var activity: Activity = .idle
    private(set) var lastCompleted: ReminderItem?
    private(set) var lastSaved: ReminderItem?
    private(set) var uncertainCreate: ReminderCreateRecord?
    var selectedListID = "" { didSet { queueDraftSave() } }
    var draft = ReminderDraft() { didSet { queueDraftSave() } }
    private var dueDate = Date().addingTimeInterval(3600) { didSet { queueDraftSave() } }
    private var unfinishedDue: (date: Date, text: String)?
    var hasDueDate = false {
        didSet {
            if !hasDueDate { unfinishedDue = nil }
            queueDraftSave()
        }
    }
    var reviewing = false
    var error = ""
    let controlled: Bool
    @ObservationIgnored private let service: any AppleReminderService
    @ObservationIgnored private var store: LocalStore?
    @ObservationIgnored private var draftSave: Task<Void, Never>?
    @ObservationIgnored private var restoring = false

    init(controlled: Bool = false) {
        #if DEBUG
        self.controlled = controlled
        service = controlled ? ControlledAppleReminders() : NativeAppleReminders()
        #else
        self.controlled = false
        service = NativeAppleReminders()
        #endif
    }

    var isBusy: Bool { activity != .idle }
    var repeatFrequency = "none" { didSet { queueDraftSave() } }
    var repeatCount = 4 { didSet { queueDraftSave() } }

    private var timeZone: TimeZone { TimeZone(identifier: draft.timeZoneID) ?? .current }

    var dueDay: Date {
        get { unfinishedDue?.date ?? dueDate }
        set { updateDue(date: newValue, text: dueTime) }
    }

    var dueTime: String {
        get { unfinishedDue?.text ?? ClockTime.display(dueDate, in: timeZone) }
        set { updateDue(date: dueDay, text: newValue) }
    }

    var unavailableTime: Bool { unfinishedDue != nil && ClockTime(dueTime) != nil }

    private func updateDue(date: Date, text: String) {
        let day = LocalDay(containing: date, in: timeZone)
        guard let time = ClockTime(text) else { unfinishedDue = (date, text); return }
        switch ZonedDateResolver.resolve(day: day, hour: time.hour, minute: time.minute, timeZoneID: draft.timeZoneID) {
        case .valid(let instant):
            dueDate = instant
        case .ambiguous(let first, let last):
            dueDate = timeZone.secondsFromGMT(for: dueDate) == timeZone.secondsFromGMT(for: last) ? last : first
        case .nonexistent:
            unfinishedDue = (date, text)
            return
        }
        unfinishedDue = nil
    }

    var preparedDraft: ReminderDraft {
        var value = draft
        value.listID = selectedListID
        value.dueDate = hasDueDate ? dueDate : nil
        value.recurrence = (hasDueDate ? RecurrenceRule.Frequency(rawValue: repeatFrequency) : nil).map {
            RecurrenceRule(frequency: $0, end: .count(repeatCount))
        }
        return value
    }

    var canReview: Bool { permission == .granted && !isBusy && unfinishedDue == nil && uncertainCreate == nil && (try? preparedDraft.validated()) != nil }
    var selectedListName: String { lists.first(where: { $0.id == selectedListID }).map { $0.title + " · " + $0.source } ?? "Choose a list" }

    func refreshPermission() async {
        guard permission != .notDetermined || awaitingPermission else { return }
        let access = await service.permission()
        guard access != permission else { return }
        if access == .granted {
            await start()
        } else {
            updatePermission(access)
        }
    }

    private func updatePermission(_ access: ReminderPermission) {
        permission = access
        if access != .notDetermined { awaitingPermission = false }
        guard access != .granted else { return }
        lists = []
        items = []
        lastCompleted = nil
        lastSaved = nil
        reviewing = false
    }

    func restoreDraft(from store: LocalStore) async throws {
        let saved = try await store.reminderWorkspaceDraft()
        let record = try await store.reminderCreateRecord()
        restoring = true
        defer { restoring = false }
        if let saved {
            draft = saved.draft; selectedListID = saved.draft.listID
            dueDate = saved.draft.dueDate ?? saved.dueDateFallback; hasDueDate = saved.draft.dueDate != nil
            repeatFrequency = saved.draft.recurrence?.frequency.rawValue ?? "none"
            if case .count(let count) = saved.draft.recurrence?.end { repeatCount = count }
        }
        self.store = store
        if let record {
            if let completed = record.result {
                lastSaved = completed
                if preparedDraft == record.draft { clearSavedDraft() }
            } else { uncertainCreate = record }
        }
    }

    func start(store: LocalStore? = nil) async {
        guard !isBusy else { return }
        activity = .loading; defer { activity = .idle }
        error = ""
        if self.store == nil, let store {
            do { try await restoreDraft(from: store) }
            catch { report(error); return }
        }
        updatePermission(await service.permission())
        guard permission == .granted else { return }
        do {
            let available = try await service.lists()
            guard permission == .granted else { return }
            lists = available
            if !lists.contains(where: { $0.id == selectedListID }) { selectedListID = lists.first?.id ?? "" }
            try await loadSelectedList()
        } catch { report(error) }
    }

    func requestAccess() async {
        guard !isBusy else { return }
        activity = .loading
        do {
            updatePermission(try await service.requestAccess())
            awaitingPermission = permission == .notDetermined
        }
        catch { report(error); updatePermission(await service.permission()); activity = .idle; return }
        activity = .idle
        await start()
    }

    func refresh() async {
        guard permission == .granted, !isBusy else { return }
        activity = .loading; defer { activity = .idle }
        error = ""
        do { try await loadSelectedList() } catch { report(error) }
    }

    func review() {
        guard permission == .granted, uncertainCreate == nil, unfinishedDue == nil else { return }
        do { _ = try preparedDraft.validated(); reviewing = true; error = "" }
        catch { report(error) }
    }

    func create() async -> Bool {
        guard permission == .granted, !isBusy, reviewing, unfinishedDue == nil, uncertainCreate == nil else { return false }
        activity = .saving; defer { activity = .idle }
        error = ""
        var record = ReminderCreateRecord(draft: preparedDraft)
        do {
            let draft = try preparedDraft.validated()
            if let store {
                try await flushDraft()
                try await store.saveReminderCreateRecord(record)
            }
            uncertainCreate = record
            let saved = try await service.create(draft: draft)
            if permission == .granted {
                lastSaved = saved
                items.append(saved)
            }
            record.result = saved
            uncertainCreate = record
            try await store?.saveReminderCreateRecord(record)
            uncertainCreate = nil
            clearSavedDraft()
            reviewing = false
            try await flushDraft()
            return true
        } catch {
            report(error)
            if let failure = error as? SchedulingError, [.invalidDraft, .invalidRecurrence, .permission, .readOnly, .notFound].contains(failure) {
                uncertainCreate = nil
                do { try await store?.clearReminderCreateRecord() } catch { report(error) }
            }
            return false
        }
    }

    func complete(_ item: ReminderItem) async {
        guard permission == .granted, !isBusy else { return }
        activity = .completing(item.id); defer { activity = .idle }
        error = ""
        do {
            let saved = try await service.setCompleted(item: item, completed: true)
            guard permission == .granted else { return }
            items.removeAll { $0.id == saved.id }
            lastCompleted = saved
            if saved.isRecurring { try await loadSelectedList() }
        } catch { report(error) }
    }

    func undoCompletion() async {
        guard permission == .granted, !isBusy, let item = lastCompleted, !item.isRecurring else { return }
        activity = .completing(item.id); defer { activity = .idle }
        error = ""
        do {
            let saved = try await service.setCompleted(item: item, completed: false)
            guard permission == .granted else { return }
            if saved.draft.listID == selectedListID, !items.contains(where: { $0.id == saved.id }) { items.append(saved) }
            lastCompleted = nil
        } catch { report(error) }
    }

    private func loadSelectedList() async throws {
        guard !selectedListID.isEmpty else { items = []; return }
        let selection = selectedListID
        let values = try await service.reminders(listID: selection)
        if permission == .granted, selectedListID == selection { items = values }
    }

    func flushDraft() async throws {
        draftSave?.cancel()
        try await store?.saveReminderWorkspaceDraft(ReminderWorkspaceDraft(draft: preparedDraft, dueDateFallback: dueDate))
    }

    func finishCheckingUncertainCreate() async {
        guard !isBusy, uncertainCreate != nil else { return }
        activity = .loading; defer { activity = .idle }
        do { try await store?.clearReminderCreateRecord(); uncertainCreate = nil; error = "" }
        catch { report(error) }
    }

    func keepSavedReceipt() async {
        guard !isBusy, let record = uncertainCreate, record.result != nil else { return }
        activity = .loading; defer { activity = .idle }
        do {
            try await store?.saveReminderCreateRecord(record)
            uncertainCreate = nil; clearSavedDraft(); reviewing = false; error = ""
            try await flushDraft()
        }
        catch { report(error) }
    }

    private func clearSavedDraft() {
        draft = ReminderDraft(); hasDueDate = false; repeatFrequency = "none"; repeatCount = 4
    }

    private func queueDraftSave() {
        guard !restoring, let store else { return }
        draftSave?.cancel()
        let value = ReminderWorkspaceDraft(draft: preparedDraft, dueDateFallback: dueDate)
        draftSave = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(250))
                try await store.saveReminderWorkspaceDraft(value)
            } catch is CancellationError {} catch { self?.report(error) }
        }
    }

    private func report(_ error: any Error) {
        if error is CancellationError { return }
        switch error as? SchedulingError {
        case .readOnly: self.error = "This Reminders list no longer accepts changes. Choose a writable list. Your draft is kept."
        case .notFound: self.error = "This reminder or list is no longer available. Refresh Apple Reminders."
        case .changed: self.error = "The reminder changed in another app. Refresh before changing it again."
        case .permission:
            if permission == .granted { updatePermission(.denied) }
            self.error = "Reminders access is unavailable. Your calendar permissions are unchanged."
        case .invalidDraft: self.error = "Check the reminder title, list, due date, and priority. Your draft is kept."
        case .some(let failure): self.error = failure.message
        case .none: self.error = "Apple Reminders could not confirm the change. Your draft is kept. Check the original save before creating another reminder."
        }
    }
}
