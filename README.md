<div align="center">
  <h1>ScrobbleKit</h1>
</div>

An open-source Last.fm scrobbler for iPhone, iPad, and Mac.

> [!WARNING]
> ScrobbleKit is still early software. Expect rough edges, missing features, and the occasional crash.

## Installation

### iOS and iPadOS

[Join the TestFlight](https://testflight.apple.com/join/CemFJ3nW)

### macOS

Install with Homebrew:

```sh
brew tap diogowho/tap
brew install --cask scrobblekit
```

Or, download [ScrobbleKit.dmg from Releases](https://github.com/diogowho/ScrobbleKit/releases) and move `ScrobbleKit.app` to Applications.

## What it does

* Scrobbles your listening to Last.fm
* Sends requests only to Last.fm — no analytics or tracking
* Cleans up track, artist, and album names for better Last.fm matches
* Lets you choose which apps to scrobble from on macOS
* Has a native interface for iOS, iPadOS, and macOS

## Requirements

* iOS and iPadOS 26 or later
* macOS 26 or later; currently tested on macOS 27

## What it doesn't do (yet)

* ListenBrainz and other scrobbling services are not supported

## Known caveats

On iOS, ScrobbleKit cannot reliably monitor Apple Music while the phone is locked. iOS suspends background apps that are not playing their own audio, so tracks played during a locked session may be missed or scrobbled out of order. For more reliable tracking with ScrobbleKit open, enable **Keep screen awake while tracking**. It prevents the display from sleeping, which improves live tracking at the cost of battery life.

## License

[AGPL-3.0](./LICENSE). You can use and modify ScrobbleKit, as long as you keep derivative work open source under the same licence.
