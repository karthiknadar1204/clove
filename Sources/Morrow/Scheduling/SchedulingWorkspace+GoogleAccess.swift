import MorrowCore

extension SchedulingWorkspace {
    func resumeAfterGrant(connectionID: String) async {
        let previousDestination = destinationID
        let requestedMeet = includeMeet
        await reloadChoices()
        guard !Task.isCancelled, !isEditing, !outcomeUnknown else { return }
        let calendars = choices.filter { choice in
            guard case .google(let account, _) = choice.destination else { return false }
            return account == connectionID
        }
        guard !calendars.contains(where: { $0.id == previousDestination }),
              let calendar = calendars.first(where: { $0.permitsMeet }) ?? calendars.first,
              destinationID != calendar.id else { return }
        destinationID = calendar.id
        includeMeet = requestedMeet && calendar.permitsMeet
        invitationsConfirmed = false
        chooseDestination()
    }
}
