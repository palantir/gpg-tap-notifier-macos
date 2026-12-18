// Copyright 2026 Palantir Technologies, Inc. All rights reserved.
// Licensed under the Apache License, Version 2.0.

import AppKit
import AVFoundation
import SwiftUI
import os
import GpgTapNotifierUserDefaults

struct NotificationSoundPickerView: View {
    private let logger = Logger()

    @AppStorage(AppUserDefaults.notificationSound.key, store: AppUserDefaults.suite)
    private var notificationSound: String?

    @State private var availableSounds: [NotificationSoundFile] = []
    @State private var installError: Error?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker("Notification sound:", selection: selection) {
                Text("System Default").tag(String?.none)
                Divider()
                ForEach(availableSounds) { sound in
                    Text(sound.displayName).tag(String?.some(sound.fileName))
                }
                // Keep a configured value that no longer exists on disk
                // selectable rather than showing a blank menu.
                if let notificationSound = notificationSound,
                   !availableSounds.contains(where: { $0.fileName == notificationSound }) {
                    Text(notificationSound).tag(String?.some(notificationSound))
                }
            }
            .frame(maxWidth: 320)

            if let installError = installError {
                Text("Failed to set notification sound: \(installError.localizedDescription)")
                    .font(.caption)
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Add .aiff, .aif, .wav or .caf files shorter than 30 seconds to ~/Library/Sounds to see them here.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear {
            availableSounds = NotificationSoundFile.discover()
        }
        // Pick up sounds added to ~/Library/Sounds while the app was in the background.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            availableSounds = NotificationSoundFile.discover()
        }
    }

    private var selection: Binding<String?> {
        Binding(
            get: { notificationSound },
            set: { newValue in
                guard let fileName = newValue else {
                    installError = nil
                    notificationSound = nil
                    NSSound.beep()
                    return
                }
                guard let sound = availableSounds.first(where: { $0.fileName == fileName }) else {
                    // N.B. A value that wasn't discovered can only be the
                    // already-configured one, so there's nothing to install.
                    return
                }
                do {
                    try sound.validate()
                    try sound.install()
                    installError = nil
                    notificationSound = fileName
                    NSSound(contentsOf: sound.url, byReference: true)?.play()
                } catch {
                    logger.error("Failed to set notification sound \(sound.url.path, privacy: .public): \(error.localizedDescription, privacy: .public)")
                    installError = error
                }
            })
    }
}

struct NotificationSoundFile: Identifiable {
    let url: URL

    var id: String { fileName }
    var fileName: String { url.lastPathComponent }
    var displayName: String { url.deletingPathExtension().lastPathComponent }

    private static let supportedExtensions: Set<String> = ["aiff", "aif", "wav", "caf"]

    // The encodings and maximum duration UNNotificationSound documents.
    // Anything else makes macOS silently play the default sound.
    private static let supportedFormatIDs: Set<AudioFormatID> = [kAudioFormatLinearPCM, kAudioFormatAppleIMA4, kAudioFormatULaw, kAudioFormatALaw]
    private static let maxDurationSecs = 30.0

    /// The directory UNNotificationSound(named:) searches for sounds shared
    /// through the App Group.
    static func installedSoundsDirectory() throws -> URL {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppUserDefaults.SUITE_NAME) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return container
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Sounds", isDirectory: true)
    }

    /// Finds sounds in the standard macOS sound directories. Earlier
    /// directories take precedence when two contain the same file name. The
    /// App Group directory is searched last so that its copies never shadow
    /// an updated original.
    static func discover() -> [NotificationSoundFile] {
        let fileManager = FileManager.default
        let searchDirectories = [
            fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Sounds", isDirectory: true),
            URL(fileURLWithPath: "/Library/Sounds", isDirectory: true),
            URL(fileURLWithPath: "/System/Library/Sounds", isDirectory: true),
            try? installedSoundsDirectory(),
        ].compactMap { $0 }

        var soundsByFileName: [String: NotificationSoundFile] = [:]
        for directory in searchDirectories {
            let contents = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
            for url in contents where supportedExtensions.contains(url.pathExtension.lowercased()) {
                let sound = NotificationSoundFile(url: url)
                if soundsByFileName[sound.fileName] == nil {
                    soundsByFileName[sound.fileName] = sound
                }
            }
        }

        return soundsByFileName.values.sorted {
            $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending
        }
    }

    func validate() throws {
        let file = try AVAudioFile(forReading: url)
        let format = file.fileFormat
        let durationSecs = Double(file.length) / format.sampleRate
        guard Self.supportedFormatIDs.contains(format.streamDescription.pointee.mFormatID),
              durationSecs < Self.maxDurationSecs else {
            throw NotificationSoundError.unsupportedSound(fileName: fileName)
        }
    }

    /// Copies this sound into the App Group container so the agent can play it.
    func install() throws {
        let fileManager = FileManager.default
        let directory = try Self.installedSoundsDirectory()
        let destination = directory.appendingPathComponent(fileName)

        if url.standardizedFileURL == destination.standardizedFileURL {
            return
        }

        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.copyItem(at: url.resolvingSymlinksInPath(), to: destination)
    }
}

enum NotificationSoundError: LocalizedError {
    case unsupportedSound(fileName: String)

    var errorDescription: String? {
        switch self {
        case .unsupportedSound(let fileName):
            return "\(fileName) can't be used for notifications. Use uncompressed, IMA4, µ-law or A-law audio shorter than 30 seconds."
        }
    }
}

struct NotificationSoundPickerView_Previews: PreviewProvider {
    static var previews: some View {
        NotificationSoundPickerView()
    }
}
