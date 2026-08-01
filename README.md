<div align="center">
  <h1>ScrobbleKit</h1>
</div>

> [!WARNING]
> ScrobbleKit is still very barebones. Expect bugs, missing features, and the occasional crash.

## Installation

### iOS and iPadOS

[Join the TestFlight](https://testflight.apple.com/join/CemFJ3nW)

### macOS

ScrobbleKit can be installed with Homebrew:

```sh
brew tap diogowho/tap
brew install --cask scrobblekit
```

Alternatively, download [ScrobbleKit.zip from Releases](https://github.com/diogowho/ScrobbleKit/releases), unzip it, and move `ScrobbleKit.app` to your Applications folder.

## What it does

* Scrobbles to Last.fm
* Doesn't call home (only Last.fm endpoints)
* Doesn't track you
* Doesn't cost a dime
* Name correction (tracks/artists/albums should* match Last.fm's standards)
* Native UI
* iOS/iPadOS (26+)
* macOS (26+)

## What it doesn't do (yet)

* No support for ListenBrainz or other platforms
* Only tested on macOS 27 (your mileage may vary on older versions)

## Known caveats

* On iOS, ScrobbleKit cannot reliably monitor Apple Music while the phone is locked. iOS suspends background apps that aren't playing their own audio, so tracks played during a locked session may be missed or scrobbled out of order :(

## License

[AGPL 3.0](./LICENSE). Do what you want with it, but keep it open.
