import AppKit
import Carbon.HIToolbox

/// A shortcut through the Carbon hot key API (needs no permission).
/// With `repeats`, holding the key repeats the action at the system key-repeat rate.
@MainActor
final class HotKey {
    private var ref: EventHotKeyRef?
    private let action: () -> Void
    private let repeats: Bool
    private var repeatTimer: Timer?
    private let id: UInt32

    private static var registry: [UInt32: HotKey] = [:]
    private static var nextID: UInt32 = 1
    private static var handlerInstalled = false

    init(keyCode: Int, modifiers: Int, repeats: Bool = false, action: @escaping () -> Void) {
        self.action = action
        self.repeats = repeats
        self.id = HotKey.nextID
        HotKey.nextID += 1
        HotKey.registry[id] = self
        HotKey.installHandler()
        let hkID = EventHotKeyID(signature: OSType(0x4E4D_4B59), id: id) // 'NMKY'
        RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), hkID, GetApplicationEventTarget(), 0, &ref)
    }

    /// One handler for every hot key; it routes by id.
    private static func installHandler() {
        guard !handlerInstalled else { return }
        handlerInstalled = true
        var specs = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ -> OSStatus in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var hkID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &hkID)
            let id = hkID.id
            let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let key = HotKey.registry[id] else { return }
                    if pressed { key.pressed() } else { key.released() }
                }
            }
            return noErr
        }, specs.count, &specs, nil, nil)
    }

    private func pressed() {
        action()
        guard repeats else { return }
        repeatTimer?.invalidate()
        let interval = max(NSEvent.keyRepeatInterval, 0.02)
        repeatTimer = Timer.scheduledTimer(withTimeInterval: NSEvent.keyRepeatDelay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.ref != nil else { return }
                self.action()
                self.repeatTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.action() }
                }
            }
        }
    }

    private func released() {
        repeatTimer?.invalidate()
        repeatTimer = nil
    }

    func unregister() {
        released()
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
        HotKey.registry[id] = nil
    }
}
