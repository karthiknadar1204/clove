import AppKit
import Carbon
import Observation
import MorrowCore

@Observable
@MainActor
final class GlobalShortcuts {
    private(set) var bindings: [ShortcutAction: ShortcutChord] = [:]
    private(set) var recording: ShortcutAction?
    private(set) var candidate: ShortcutChord?
    private(set) var candidateAction: ShortcutAction?
    private(set) var error: String?
    var onInvoke: ((ShortcutAction) -> Void)?
    var onConflict: (() -> Void)?
    private let preferences: UserDefaults
    private var registrations: [ShortcutAction: (EventHotKeyRef, UInt32)] = [:]
    private var handler: EventHandlerRef?
    private weak var recordingWindow: NSWindow?
    private var monitor: Any?
    private var resignObserver: NSObjectProtocol?
    private var nextID: UInt32 = 100
    private static let signature: UInt32 = 0x434C4F56

    init(preferences: UserDefaults) { self.preferences = preferences }
    func install() {
        guard handler == nil else { return }
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr else { return OSStatus(eventNotHandledErr) }
            return MainActor.assumeIsolated {
                let owner = Unmanaged<GlobalShortcuts>.fromOpaque(context).takeUnretainedValue()
                guard id.signature == GlobalShortcuts.signature,
                      let action = owner.registrations.first(where: { $0.value.1 == id.id })?.key else { return OSStatus(eventNotHandledErr) }
                if owner.recording != nil, let chord = owner.bindings[action] {
                    owner.candidate = chord; owner.cancelRecording(); return noErr
                }
                owner.onInvoke?(action)
                return noErr
            }
        }, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else { error = "Global shortcuts are unavailable. In-app commands still work."; return }
        for action in ShortcutAction.allCases {
            if let data = preferences.data(forKey: "shortcut." + action.rawValue), let chord = try? JSONDecoder().decode(ShortcutChord.self, from: data) {
                do { try register(chord, for: action) }
                catch { self.error = "A saved shortcut is unavailable. Choose another key combination." }
            }
        }
    }
    func record(_ action: ShortcutAction) {
        cancelRecording()
        guard let window = NSApp.keyWindow else { return }
        candidate = nil
        candidateAction = action
        recording = action
        recordingWindow = window
        error = nil
        resignObserver = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.cancelRecording() }
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.recording != nil else { return event }
            guard let target = self.recordingWindow, target.isKeyWindow, event.window === target else {
                self.cancelRecording()
                return event
            }
            if event.keyCode == 53 { self.cancelRecording(); return nil }
            var modifiers: ShortcutModifiers = []
            if event.modifierFlags.contains(.command) { modifiers.insert(.command) }
            if event.modifierFlags.contains(.control) { modifiers.insert(.control) }
            if event.modifierFlags.contains(.option) { modifiers.insert(.option) }
            if event.modifierFlags.contains(.shift) { modifiers.insert(.shift) }
            let names: [UInt16: String] = [79: "F18", 80: "F19", 90: "F20"]
            let chord = ShortcutChord(keyCode: UInt32(event.keyCode), modifiers: modifiers, keyLabel: names[event.keyCode] ?? event.charactersIgnoringModifiers ?? "Key \(event.keyCode)")
            guard chord.isAllowed else { self.error = "Use Command or Control with a key. Standard macOS navigation keys are reserved."; return nil }
            self.candidate = chord; self.cancelRecording()
            return nil
        }
    }
    func cancelRecording() {
        guard recording != nil else { return }
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        monitor = nil
        resignObserver = nil
        recordingWindow = nil
        recording = nil
        if candidate == nil { candidateAction = nil }
        error = nil
    }
    func saveCandidate() {
        guard let candidate, let candidateAction else { return }
        do { try register(candidate, for: candidateAction); self.candidate = nil; error = nil }
        catch { self.error = "That shortcut is unavailable or already in use. Your previous working shortcut is unchanged."; onConflict?() }
    }
    func register(_ chord: ShortcutChord, for action: ShortcutAction) throws {
        guard chord.isAllowed, handler != nil else { throw LinkOpeningError.failedToOpen }
        if let current = bindings[action], current.keyCode == chord.keyCode && current.modifiers == chord.modifiers { return }
        var carbon: UInt32 = 0
        if chord.modifiers.contains(.command) { carbon |= UInt32(cmdKey) }
        if chord.modifiers.contains(.control) { carbon |= UInt32(controlKey) }
        if chord.modifiers.contains(.option) { carbon |= UInt32(optionKey) }
        if chord.modifiers.contains(.shift) { carbon |= UInt32(shiftKey) }
        nextID &+= 1
        var reference: EventHotKeyRef?
        let id = EventHotKeyID(signature: Self.signature, id: nextID)
        guard RegisterEventHotKey(chord.keyCode, carbon, id, GetApplicationEventTarget(), 0, &reference) == noErr, let reference else { throw LinkOpeningError.failedToOpen }
        if let old = registrations[action] {
            guard UnregisterEventHotKey(old.0) == noErr else { UnregisterEventHotKey(reference); throw LinkOpeningError.failedToOpen }
        }
        registrations[action] = (reference, nextID); bindings[action] = chord
        preferences.set(try JSONEncoder().encode(chord), forKey: "shortcut." + action.rawValue)
    }
    func remove(_ action: ShortcutAction) {
        guard let old = registrations[action] else { return }
        guard UnregisterEventHotKey(old.0) == noErr else { error = "The shortcut could not be removed. Try again."; return }
        registrations[action] = nil; bindings[action] = nil; preferences.removeObject(forKey: "shortcut." + action.rawValue)
    }
    func keepPrevious() { candidate = nil; candidateAction = nil; error = nil; cancelRecording() }
    #if DEBUG
    func dispatchRegisteredEventForProbe(_ action: ShortcutAction) -> Bool {
        guard let registration = registrations[action] else { return false }
        var event: EventRef?
        guard CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), GetCurrentEventTime(), EventAttributes(kEventAttributeUserEvent), &event) == noErr, let event else { return false }
        defer { ReleaseEvent(event) }
        var id = EventHotKeyID(signature: Self.signature, id: registration.1)
        guard SetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &id) == noErr else { return false }
        return SendEventToEventTarget(event, GetApplicationEventTarget()) == noErr
    }
    #endif
    func stop() {
        cancelRecording()
        for registration in registrations.values { UnregisterEventHotKey(registration.0) }
        registrations.removeAll()
        if let handler { RemoveEventHandler(handler) }; handler = nil
    }
}
