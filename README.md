# Ventus Core

The shared core of [Ventus](https://github.com/southfox/ventus): the forecast domain, stores, forecast-provider contract and the app's screens, as a Swift package for iOS, iPadOS, macOS, watchOS, tvOS and visionOS 26.

Copied from `southfox/ventus` (`dev` at 2aaa59d); earlier history is in that repository.

## Use

```swift
.package(url: "https://github.com/southfox/ventus-core.git", from: "0.1.0")
```

Product: `Ventus`.

## Test

```sh
swift test
```

`testCityTableMatchesTheWebsite` runs only when the Ventus website is checked out next to this package.

## Plan

Forecast providers live in their own repositories and depend on this package; the apps register the providers they ship. See [southfox/ventus#396](https://github.com/southfox/ventus/issues/396).

## License

MIT — see [LICENSE](LICENSE).
