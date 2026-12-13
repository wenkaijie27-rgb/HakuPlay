import Carbon
import Foundation

@MainActor
public final class GlobalHotKeyManager {
    private struct Registration {
        let hotKeyRef: EventHotKeyRef
        let handler: @MainActor () -> Void
    }

    private var registrations: [UInt32: Registration] = [:]
    private var eventHandlerRef: EventHandlerRef?
    private var nextID: UInt32 = 1

    public init() {
        installCarbonEventHandler()
    }

    @discardableResult
    public func register(
        keyCode: UInt32,
        carbonModifiers: UInt32,
        handler: @escaping @MainActor () -> Void
    ) -> UInt32? {
        let id = nextID
        nextID += 1

        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: fourCharCode("HAKU"), id: id)
        let status = RegisterEventHotKey(
            keyCode,
            carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        guard status == noErr, let hotKeyRef else {
            return nil
        }

        registrations[id] = Registration(hotKeyRef: hotKeyRef, handler: handler)
        return id
    }

    /// Registers default `⇧⌘T` global shortcut (kVK_ANSI_T = 17).
    @discardableResult
    public func registerDefaultOCRHotKey(handler: @escaping @MainActor () -> Void) -> UInt32? {
        register(
            keyCode: UInt32(kVK_ANSI_T),
            carbonModifiers: UInt32(cmdKey | shiftKey),
            handler: handler
        )
    }

    public func unregisterAll() {
        for (_, reg) in registrations {
            UnregisterEventHotKey(reg.hotKeyRef)
        }
        registrations.removeAll()
        if let handlerRef = eventHandlerRef {
            RemoveEventHandler(handlerRef)
            eventHandlerRef = nil
        }
    }

    private func installCarbonEventHandler() {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        var ref: EventHandlerRef?
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData -> OSStatus in
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }
                var hotKeyID = EventHotKeyID()
                let err = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard err == noErr else { return err }
                let manager = Unmanaged<GlobalHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
                let targetID = hotKeyID.id
                DispatchQueue.main.async {
                    manager.dispatch(hotKeyID: targetID)
                }
                return noErr
            },
            1,
            &eventSpec,
            selfPtr,
            &ref
        )
        if status == noErr {
            self.eventHandlerRef = ref
        }
    }

    private func dispatch(hotKeyID: UInt32) {
        registrations[hotKeyID]?.handler()
    }

    private func fourCharCode(_ string: String) -> OSType {
        var result: OSType = 0
        for byte in string.utf8.prefix(4) {
            result = (result << 8) + OSType(byte)
        }
        return result
    }
}
