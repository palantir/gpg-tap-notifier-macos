// Copyright 2026 Palantir Technologies, Inc. All rights reserved.
// Licensed under the Apache License, Version 2.0.

import AppKit
import SwiftUI
import GpgTapNotifierUserDefaults

struct NotificationSoundPickerView: View {
    @ObservedObject var model: NotificationSoundViewModel

    @AppStorage(AppUserDefaults.reminderDeliveryMechanism.key, store: AppUserDefaults.suite)
    private var reminderDeliveryMechanism = AppUserDefaults.reminderDeliveryMechanism.getDefault()

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Notification sound:")
                Spacer()

                Picker("Notification sound:", selection: Binding(get: { model.selectedSound }, set: model.select)) {
                    Text("System Default").tag(String?.none)
                    Divider()
                    ForEach(model.availableSounds) { sound in
                        Text(sound.displayName).tag(String?.some(sound.fileName))
                    }
                    // Keep a configured value that no longer exists on disk
                    // selectable rather than showing a blank menu.
                    if let selectedSound = model.selectedSound,
                       !model.availableSounds.contains(where: { $0.fileName == selectedSound }) {
                        Text(selectedSound).tag(String?.some(selectedSound))
                    }
                }
                .labelsHidden()
                .fixedSize()
            }
            // The Alert HUD doesn't play a sound.
            .disabled(reminderDeliveryMechanism != .notificationCenter)

            if let lastError = model.lastError {
                Text("Failed to set notification sound: \(lastError.localizedDescription)")
                    .font(.caption)
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear {
            model.refresh()
        }
        // Pick up sounds added to ~/Library/Sounds while the app was in the background.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refresh()
        }
    }
}

struct NotificationSoundPickerView_Previews: PreviewProvider {
    static var previews: some View {
        NotificationSoundPickerView(model: NotificationSoundViewModel())
    }
}
