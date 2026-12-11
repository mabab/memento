import AppKit
import Carbon.HIToolbox

enum HotKeys {
    private static var actions: [UInt32: () -> Void] = [:]
    private static var refs: [UInt32: EventHotKeyRef] = [:]

    static func install() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &id
            )
            DispatchQueue.main.async { HotKeys.actions[id.id]?() }
            return noErr
        }, 1, &spec, nil, nil)
    }

    @discardableResult
    static func register(id: UInt32, keyCode: Int, modifiers: Int = cmdKey | shiftKey, action: @escaping () -> Void) -> Bool {
        actions[id] = action
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(keyCode),
            UInt32(modifiers),
            EventHotKeyID(signature: OSType(0x4D45_4D4F), id: id),
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if let ref { refs[id] = ref }
        return status == noErr
    }

    static func unregister(id: UInt32) {
        if let ref = refs.removeValue(forKey: id) {
            UnregisterEventHotKey(ref)
        }
        actions[id] = nil
    }
}
