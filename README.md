# Ventus Core

The shared core of [Ventus](https://github.com/forescoop/ventus): the forecast domain, stores, forecast-provider contract and the app's screens, as a Swift package for iOS, iPadOS, macOS, watchOS, tvOS and visionOS 26.

Copied from `forescoop/ventus` (`dev` at 2aaa59d); earlier history is in that repository.

## Use

```swift
.package(url: "https://github.com/forescoop/ventus-core.git", from: "0.1.0")
```

Product: `Ventus`.

## Test

```sh
swift test
```

`testCityTableMatchesTheWebsite` runs only when the Ventus website is checked out next to this package.

## Forecast providers

The core names no provider. A provider is a type that conforms to `ForecastProviding` and lives in its own repository, depending on this package — for example [southfox/ventus-openmeteo](https://github.com/forescoop/ventus-openmeteo). Each app registers the providers it ships at launch:

```swift
ForecastProviderRegistry.register(OpenMeteoForecastService.option)
#if DEBUG
ForecastProviderRegistry.registerDevelopmentProvider(SomeProvider.option)
#endif
```

`ForecastProviderRegistry.current` is the one enabled provider, or a `CombinedForecastProvider` that offers every enabled provider's models at once. With nothing registered it is `UnavailableForecastProvider`, which fails with `noProviderRegistered`. See [southfox/ventus#396](https://github.com/forescoop/ventus/issues/396).

## Android

`android/` is the Kotlin version of the core: a Gradle build with one Android library module, `:core` (coordinates `org.forescoop.ventus:core`). It holds the models, storage, the city list and the provider contract (`ForecastProvider`, `ForecastLocation`, `ForecastProviderRegistry`, `ForecastModelSelection` in `data/provider`). Provider modules and the Ventus Android app use it as source through a Gradle composite build; nothing is published to a package registry.

```sh
cd android && ./gradlew testDebugUnitTest
```

## License

MIT — see [LICENSE](LICENSE).
