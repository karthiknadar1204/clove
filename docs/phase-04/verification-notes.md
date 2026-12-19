# Phase 04 verification notes

The initial UI run passed three scenarios. The two preferences scenarios lost foreground focus to the Codex window. Explicit activation after initial launch and restart fixed those test setup failures. The interruption monitor remains enabled.

The combined regression run passed eight of nine scenarios. The new check for typing into Search after leaving preferences failed. Two changes tested the premise that the command reached the popover but its search field did not receive focus. Bringing the popover forward and requesting initial field focus did not pass that check.

The opt-in Debug presentation report confirmed that Search was visible and the popover was key. The first responder was the popover window. SwiftUI's initial focus request and default-focus preference did not focus the field in that transition. The field now uses NSTextField and requests focus on attachment and its own window's didBecomeKey notification. The focused scenario passed in Phase04-Focus-Native.xcresult. The general FormField component remains unchanged.

The report records the requested screen, popover visibility, app activation, key-window identity, responder class, and status-item visibility. It records no field contents, calendar data, or credentials. It runs only when the Debug --presentation-report flag is supplied. Release excludes that flag and the report writer.
