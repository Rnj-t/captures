import AppKit

let delegue = Delegue()
NSApplication.shared.delegate = delegue
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
