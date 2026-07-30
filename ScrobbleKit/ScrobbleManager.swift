import AppKit
import Combine
import Foundation
import MediaRemoteAdapter
import SwiftUI

@MainActor
final class ScrobbleManager: ObservableObject {
    @AppStorage("scrobblePercentage") private var scrobblePercentage = 50

    private let lastFM = LastFMClient(
        apiKey: Constants.lastfmApiKey,
        apiSecret: Constants.lastfmApiSecret
    )

    private let mediaController = MediaController()

    @Published var isAuthenticated = false
    @Published var username: String?
    @Published var pendingToken: String?

    @Published var nowPlayingTitle: String?
    @Published var nowPlayingArtist: String?
    @Published var isPlaying = false

    private var sessionKey: String?
    private var currentTrackKey: String?
    private var trackArtist: String?
    private var trackTitle: String?
    private var trackAlbum: String?
    private var trackDuration: Int? // seconds
    private var trackStartedAt: Date? // estimated wall-clock start of this track
    private var playedSeconds: Int = 0
    private var hasSentNowPlaying = false
    private var hasScrobbled = false
    private var tickTimer: Timer?

    init() {
        sessionKey = KeychainHelper.load(forKey: "sessionKey")
        username = KeychainHelper.load(forKey: "username")
        isAuthenticated = sessionKey != nil

        mediaController.onTrackInfoReceived = { [weak self] trackInfo in
            Task { @MainActor in
                self?.handle(trackInfo: trackInfo)
            }
        }
        mediaController.onListenerTerminated = {
            Task { @MainActor in
                // TODO: Handle this better
                NSApplication.shared.terminate(nil)
            }
        }

        mediaController.startListening()
        startTicking()
    }

    deinit {
        tickTimer?.invalidate()
    }

    // MARK: - Last.fm auth flow

    func connect() {
        Task {
            do {
                let token = try await lastFM.getToken()
                pendingToken = token
                NSWorkspace.shared.open(lastFM.authURL(for: token))
            } catch {
                print(error.localizedDescription)
            }
        }
    }

    func finishConnecting() {
        guard let token = pendingToken else { return }
        Task {
            do {
                let (key, name) = try await lastFM.getSession(token: token)
                sessionKey = key
                username = name
                isAuthenticated = true
                pendingToken = nil
                KeychainHelper.save(key, forKey: "sessionKey")
                KeychainHelper.save(name, forKey: "username")
            } catch {
                print(error.localizedDescription)
            }
        }
    }

    func disconnect() {
        sessionKey = nil
        username = nil
        isAuthenticated = false
        pendingToken = nil
        KeychainHelper.delete(forKey: "sessionKey")
        KeychainHelper.delete(forKey: "username")
    }

    // MARK: - Media handling

    private func handle(trackInfo: TrackInfo?) {
        guard let payload = trackInfo?.payload,
              let artist = payload.artist, !artist.isEmpty,
              let title = payload.title, !title.isEmpty
        else {
            nowPlayingTitle = nil
            nowPlayingArtist = nil
            isPlaying = false
            currentTrackKey = nil
            return
        }

        let correctedArtist = ArtistNameCorrection.getPrimaryArtist(from: artist)
        let cleanedTitle = TrackNameCorrection.cleanTrackName(title)
        let cleanedAlbum = payload.album.map { TrackNameCorrection.cleanAlbumName($0) }
        let key = "\(payload.bundleIdentifier ?? "")|\(correctedArtist)|\(cleanedTitle)|\(cleanedAlbum ?? "")"
        nowPlayingArtist = correctedArtist
        nowPlayingTitle = cleanedTitle
        isPlaying = payload.isPlaying ?? ((payload.playbackRate ?? 0) > 0)

        if key != currentTrackKey {
            // Reset scrobble bookkeeping when a different track starts
            currentTrackKey = key
            trackArtist = correctedArtist
            trackTitle = cleanedTitle
            trackAlbum = cleanedAlbum
            trackDuration = payload.durationMicros.map { Int($0 / 1_000_000) }

            let elapsed = payload.currentElapsedTime ?? 0
            trackStartedAt = Date().addingTimeInterval(-elapsed)
            playedSeconds = Int(elapsed)
            hasSentNowPlaying = false
            hasScrobbled = false
        }

        if isAuthenticated, isPlaying, !hasSentNowPlaying, let sessionKey {
            hasSentNowPlaying = true
            let duration = trackDuration
            let album = trackAlbum
            Task {
                try? await lastFM.updateNowPlaying(
                    artist: correctedArtist, track: cleanedTitle, album: album,
                    durationSeconds: duration, sessionKey: sessionKey
                )
            }
        }
    }

    // MARK: - Scrobble-rule ticking

    private func startTicking() {
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }

    private func tick() {
        guard isAuthenticated, isPlaying, !hasScrobbled,
              let sessionKey, let artist = trackArtist, let title = trackTitle,
              let duration = trackDuration, duration >= 30 else { return }

        playedSeconds += 1

        // Calculate threshold based on UserDefaults
        let percentageThreshold = Double(scrobblePercentage) / 100.0
        let thresholdSeconds = Int(Double(duration) * percentageThreshold)

        // Don't scrobble before 30 seconds
        let finalThreshold = max(thresholdSeconds, 30)

        guard playedSeconds >= finalThreshold else { return }

        hasScrobbled = true
        let startedAt = Int((trackStartedAt ?? Date()).timeIntervalSince1970)
        let album = trackAlbum

        Task {
            do {
                try await lastFM.scrobble(
                    artist: artist, track: title, album: album,
                    timestamp: startedAt, durationSeconds: duration, sessionKey: sessionKey
                )
                print("Scrobbled: \(title) — \(artist)")
            } catch {
                print(error.localizedDescription)
            }
        }
    }
}
