import SwiftUI

struct PopoverRoot: View {
    let session: ShellSession
    var body: some View { ShellSurface(screen: session.model.screen, session: session) }
}
