// Copyright 2022 Palantir Technologies, Inc. All rights reserved.
// Licensed under the Apache License, Version 2.0.

import SwiftUI
import GpgTapNotifierUserDefaults

struct DeliveryMechanismChooserView: View {
    @AppStorage(AppUserDefaults.reminderDeliveryMechanism.key, store: AppUserDefaults.suite)
    var reminderDeliveryMechanism = AppUserDefaults.reminderDeliveryMechanism.getDefault()
    @AppStorage(AppUserDefaults.alertSound.key, store: AppUserDefaults.suite)
    var alertSound: String?
    @AppStorage(AppUserDefaults.alertSoundVolume.key, store: AppUserDefaults.suite)
    var alertSoundVolume = AppUserDefaults.alertSoundVolume.getDefault()

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("Delivery mechanism:")
                Spacer()

                ForEach(ReminderDeliveryMechanismOption.allCases) { option in
                    DeliveryMechanismChoiceView(option, isSelected: option == reminderDeliveryMechanism) {
                        reminderDeliveryMechanism = option
                    }
                }
            }

            Text(optionExplanation)
                .foregroundColor(.secondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            if reminderDeliveryMechanism == .alert {
                HStack(spacing: 20) {
                    Picker("Sound:", selection: $alertSound) {
                        Text("None").tag(String?.none)
                        ForEach(Self.systemSoundNames, id: \.self) { name in
                            Text(name).tag(String?.some(name))
                        }
                    }
                    .fixedSize()
                    .onChange(of: alertSound) { _ in playAlertSound() }

                    Slider(value: $alertSoundVolume, in: 0...1) {
                        Text("Volume: \(Int(alertSoundVolume * 100))%")
                            .fixedSize()
                    } minimumValueLabel: {
                        Text("0%")
                    } maximumValueLabel: {
                        Text("100%")
                    } onEditingChanged: { isEditing in
                        if !isEditing {
                            playAlertSound()
                        }
                    }
                    .disabled(alertSound == nil)
                }
            }

            HStack {
                Spacer()
                DeliveryMechanismTestButtonView()
            }
        }
    }

    var optionExplanation: String {
        switch reminderDeliveryMechanism {
        case .notificationCenter: return "If you're not seeing notifications, please make sure GPG Tap Notifier Agent is allowed to send notification in System Preferences."
        case .alert: return "Tap reminders will be shown as a centered alert similar to other macOS security prompts."
        }
    }

    private func playAlertSound() {
        guard let alertSound = alertSound, let sound = NSSound(named: alertSound) else {
            return
        }
        // Restart the sound if a previous preview is still playing.
        sound.stop()
        sound.volume = Float(alertSoundVolume)
        sound.play()
    }

    /// Sound names from /System/Library/Sounds without file extensions (e.g. "Ping").
    private static let systemSoundNames: [String] = {
        let soundsDirectory = URL(fileURLWithPath: "/System/Library/Sounds")
        let soundFiles = (try? FileManager.default.contentsOfDirectory(at: soundsDirectory, includingPropertiesForKeys: nil)) ?? []
        return soundFiles.map { $0.deletingPathExtension().lastPathComponent }.sorted()
    }()
}

struct DeliveryMechanismChooserView_Previews: PreviewProvider {
    static var previews: some View {
        DeliveryMechanismChooserView()
    }
}
