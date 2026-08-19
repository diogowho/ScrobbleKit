import AuthenticationServices
import Combine
import Foundation
import SwiftUI
#if os(macOS)
    import AppKit
    import MediaRemoteAdapter
#elseif os(iOS)
    import MediaPlayer
    import MusicKit
    import UIKit
#endif

@MainActor
final class ScrobbleManager: NSObject, ObservableObject {
    @AppStorage("scrobblePercentage") private var scrobblePercentage = 50
    @AppStorage("restrictScrobblingToSelectedApps") private var restrictScrobblingToSelectedApps = false
    @AppStorage("selectedScrobbleSources") private var selectedScrobbleSources = Data()

    private let lastFM = LastFMClient(
        apiKey: Constants.lastfmApiKey,
        apiSecret: Constants.lastfmApiSecret
    )
    #if os(iOS)
        private var authenticationSession: ASWebAuthenticationSession?
    #endif

    #if os(macOS)
        private let mediaController = MediaController()
    #elseif os(iOS)
        private let musicPlayer = MPMusicPlayerController.systemMusicPlayer
    #endif

    @Published var isAuthenticated = false
    @Published var username: String?
    @Published var pendingToken: String?

    @Published var nowPlayingTitle: String?
    @Published var nowPlayingArtist: String?
    @Published var isPlaying = false
    @Published var lastError: String?
    #if os(iOS)
        @Published var musicAuthorization: MusicAuthorization.Status?
    #endif

    private var sessionKey: String?
    private var currentTrackKey: String?
    private var trackArtist: String?
    private var trackTitle: String?
    private var trackAlbum: String?
    private var trackSourceBundleIdentifier: String?
    private var trackDuration: Int? // seconds
    private var trackStartedAt: Date? // estimated wall-clock start of this track
    private var playedSeconds: Int = 0
    private var hasSentNowPlaying = false
    private var hasScrobbled = false
    private var tickTimer: Timer?

    override init() {
        sessionKey = KeychainHelper.load(forKey: "sessionKey")
        username = KeychainHelper.load(forKey: "username")
        isAuthenticated = sessionKey != nil
        super.init()

        #if os(macOS)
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
        #else
            musicAuthorization = MusicAuthorization.currentStatus
            musicPlayer.beginGeneratingPlaybackNotifications()
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(playbackDidChange),
                name: .MPMusicPlayerControllerNowPlayingItemDidChange,
                object: musicPlayer
            )
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(playbackDidChange),
                name: .MPMusicPlayerControllerPlaybackStateDidChange,
                object: musicPlayer
            )
        #endif
        startTicking()
    }

    // MARK: - Last.fm auth flow

    func connect() {
        #if os(macOS)
            NSWorkspace.shared.open(lastFM.authURL(callbackURL: URL(string: "scrobblekit://lastfm")!))
        #else
            let session = ASWebAuthenticationSession(
                url: lastFM.authURL(callbackURL: URL(string: "scrobblekit://lastfm")!),
                callback: .customScheme("scrobblekit")
            ) { [weak self] callbackURL, error in
                Task { @MainActor in
                    guard let self else { return }
                    self.authenticationSession = nil
                    if let error {
                        if (error as? ASWebAuthenticationSessionError)?.code != .canceledLogin {
                            self.lastError = error.localizedDescription
                        }
                        return
                    }
                    if let callbackURL {
                        self.completeLastFMAuthentication(callbackURL)
                    }
                }
            }
            session.presentationContextProvider = self
            authenticationSession = session
            guard session.start() else {
                authenticationSession = nil
                lastError = "Could not start the Last.fm sign-in session."
                return
            }
        #endif
    }

    func completeLastFMAuthentication(_ callbackURL: URL) {
        guard let token = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "token" })?.value
        else {
            lastError = "Last.fm did not return an authentication token."
            return
        }
        pendingToken = token
        finishConnecting()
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
                lastError = error.localizedDescription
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

    #if os(macOS)
        private func handle(trackInfo: TrackInfo?) {
            guard let payload = trackInfo?.payload,
                  let artist = payload.artist, !artist.isEmpty,
                  let title = payload.title, !title.isEmpty
            else {
                clearCurrentTrack()
                return
            }

            guard allowsScrobbling(from: payload.bundleIdentifier) else {
                // Don't let an ignored app replace the current track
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
                trackSourceBundleIdentifier = payload.bundleIdentifier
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
                let sourceBundleIdentifier = payload.bundleIdentifier
                Task { [weak self] in
                    guard let self, allowsScrobbling(from: sourceBundleIdentifier) else { return }
                    try? await lastFM.updateNowPlaying(
                        artist: correctedArtist, track: cleanedTitle, album: album,
                        durationSeconds: duration, sessionKey: sessionKey
                    )
                }
            }
        }
    #endif

    #if os(macOS)
        private func allowsScrobbling(from bundleIdentifier: String?) -> Bool {
            guard restrictScrobblingToSelectedApps else { return true }
            guard let bundleIdentifier else { return false }
            return ScrobbleSource.load(from: selectedScrobbleSources)
                .contains { $0.bundleIdentifier == bundleIdentifier }
        }
    #endif

    private func clearCurrentTrack() {
        nowPlayingTitle = nil
        nowPlayingArtist = nil
        isPlaying = false
        currentTrackKey = nil
        trackArtist = nil
        trackTitle = nil
        trackAlbum = nil
        trackSourceBundleIdentifier = nil
        trackDuration = nil
        trackStartedAt = nil
        playedSeconds = 0
        hasSentNowPlaying = false
        hasScrobbled = false
    }

    // MARK: - Scrobble-rule ticking

    private func startTicking() {
        tickTimer = Timer.scheduledTimer(
            timeInterval: 1,
            target: self,
            selector: #selector(tickTimerFired),
            userInfo: nil,
            repeats: true
        )
    }

    @objc private func tickTimerFired() {
        tick()
    }

    private func tick() {
        #if os(iOS)
            pollAppleMusic()
        #endif
        #if os(macOS)
            guard allowsScrobbling(from: trackSourceBundleIdentifier) else {
                clearCurrentTrack()
                return
            }
        #endif
        guard isAuthenticated, isPlaying, !hasScrobbled,
              let sessionKey, let artist = trackArtist, let title = trackTitle,
              let duration = trackDuration, duration >= 30 else { return }

        #if !os(iOS)
            playedSeconds += 1
        #endif

        // Calculate threshold based on UserDefaults
        let percentageThreshold = Double(scrobblePercentage) / 100.0
        let thresholdSeconds = Int(Double(duration) * percentageThreshold)

        // Don't scrobble before 30 seconds
        let finalThreshold = max(thresholdSeconds, 30)

        guard playedSeconds >= finalThreshold else { return }

        hasScrobbled = true
        let startedAt = Int((trackStartedAt ?? Date()).timeIntervalSince1970)
        let album = trackAlbum

        let sourceBundleIdentifier = trackSourceBundleIdentifier
        Task {
            do {
                #if os(macOS)
                    guard allowsScrobbling(from: sourceBundleIdentifier) else { return }
                #endif
                try await lastFM.scrobble(
                    artist: artist, track: title, album: album,
                    timestamp: startedAt, durationSeconds: duration, sessionKey: sessionKey
                )
                print("Scrobbled: \(title) — \(artist)")
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    #if os(iOS)
        @objc private func playbackDidChange() {
            pollAppleMusic()
        }

        func requestAppleMusicAccess() {
            Task {
                musicAuthorization = await MusicAuthorization.request()
            }
        }

        private func pollAppleMusic() {
            guard musicAuthorization == .authorized,
                  let item = musicPlayer.nowPlayingItem,
                  let artistName = item.artist,
                  let songTitle = item.title
            else {
                if musicAuthorization == .authorized {
                    nowPlayingTitle = nil
                    nowPlayingArtist = nil
                    isPlaying = false
                }
                return
            }

            let artist = ArtistNameCorrection.getPrimaryArtist(from: artistName)
            let title = TrackNameCorrection.cleanTrackName(songTitle)
            let album = item.albumTitle.map(TrackNameCorrection.cleanAlbumName)
            let key = "\(item.persistentID)|\(artist)|\(title)|\(album ?? "")"
            nowPlayingArtist = artist
            nowPlayingTitle = title
            isPlaying = musicPlayer.playbackState == .playing

            if key != currentTrackKey {
                currentTrackKey = key
                trackArtist = artist
                trackTitle = title
                trackAlbum = album
                trackDuration = Int(item.playbackDuration.rounded())
                trackStartedAt = Date().addingTimeInterval(-musicPlayer.currentPlaybackTime)
                playedSeconds = Int(musicPlayer.currentPlaybackTime)
                hasSentNowPlaying = false
                hasScrobbled = false
            }

            if isPlaying {
                playedSeconds = Int(musicPlayer.currentPlaybackTime)
            }

            if isAuthenticated, isPlaying, !hasSentNowPlaying, let sessionKey {
                hasSentNowPlaying = true
                Task {
                    do {
                        try await lastFM.updateNowPlaying(
                            artist: artist, track: title, album: album,
                            durationSeconds: trackDuration, sessionKey: sessionKey
                        )
                    } catch {
                        lastError = error.localizedDescription
                    }
                }
            }
        }
    #endif
}

#if os(iOS)
    extension ScrobbleManager: ASWebAuthenticationPresentationContextProviding {
        func presentationAnchor(for _: ASWebAuthenticationSession) -> ASPresentationAnchor {
            let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first!
            return scene.keyWindow ?? ASPresentationAnchor(windowScene: scene)
        }
    }
#endif
