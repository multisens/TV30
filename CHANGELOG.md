# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Entries cover the testbed as a whole, including changes delivered through the
`tv3ws`, `infra`, `aop-shell`, `aop-cc` and `bcast-sim` submodules. Up to 1.0.0
the testbed lived in a single repository, GingaDistrib (Ginga Distributed
Framework). From 1.1.0 the TV30 monorepo aggregates the components, and
GingaDistrib remains the home of the AoP and the CC WebServices until 1.2.0,
when `aop-shell` and `tv3ws` are forked from it.

## [Unreleased]

### Added

- `CHANGELOG.md`, from GingaDistrib to 1.7.0, with version tags.

### Changed

- `README.md` aligned with the home page of the documentation site.

### Removed

- `ARCHITECTURE.md`, replaced by the architecture page of the documentation
  site.

## [1.7.0] - 2026-11-20

### Added

- Broadcast simulator (`bcast-sim` submodule and compose service): live
  simulator with a content preparation tool, per-service emission
  declarations, signaling routes and example services, including a
  broadcast-only service and a service with a stored application.
- Platform core components (`aop-cc` submodule and compose service):
  - signaling acquisition of the LLS and SLS, distributed as retained topics;
  - object proxy for objects delivered over the broadcast carousel, with
    context origins and object events;
  - Application Lifecycle Manager, which now launches the broadcaster
    application;
  - Application Context Cache.
- Signaling in JSON form (SLT, BAMT, USBD, S-TSID, BALD), with broker schemas
  for the signaling, tuning and object-event topics.
- Application Catalog built per RF channel and recomputed at each scan.
- DASH played from the MPD of the SLS and through the object proxy; HLS in
  fMP4 only.
- Application files over the S-TSID through the object proxy in
  Current service application files (C.6.4.7).
- Key bridge between the platform and every HTML document; broadband
  applications served by the object proxy under their own origin.
- Documentation site on Astro Starlight, built and published on GitHub Pages,
  with overview, quick start, architecture, guides (calling the APIs from
  another device, developing a new component, putting a broadcaster
  application on air) and troubleshooting.
- Apache-2.0 license.

### Changed

- `aop` submodule renamed to `aop-shell`; `mosquitto` service renamed to
  `mqtt-broker`.
- Video proxy of the shell removed: streams come from the external origin.

### Removed

- `bcast` submodule and service, replaced by `bcast-sim` and `aop-cc`.

## [1.6.0] - 2026-11-04

### Added

- Remote Devices API (C.6.15) version 2.0 aligned with the published
  standard, including device update and deregistration.
- API version 100.0, a proposal for the evolution of the standard, with
  remote device registration, per-class listing, communication pairs,
  WebSocket PING/PONG and a notification API.
- Remote device registrations released when the client is blocked or the
  associated application ends.
- Application state published on launch and end of the broadcaster
  application.
- End-to-end tests of versions 2.0 and 100.0 with connected devices.
- `CONTRIBUTING.md`.

### Changed

- Code comments, test scripts and Redis library translated to English.
- Client classes renamed.

## [1.5.0] - 2026-10-23

### Added

- Credential validation at the edge gateway (`tv30-auth` plugin), with
  CORS handled by the plugin.
- Broadcaster Security APIs (C.6.8): bind-context register, list and remove.
- API info and API list APIs (C.6.7.8, C.6.7.9) answered by the edge.
- SSDP discovery (C.3.4) announced by the edge, with a native announcer in
  `./tv30` and an optional `ssdp` profile for native Linux.
- One origin per broadcaster application (`<app>.apps.localhost`) and an
  external surface serving only the routes open to non-local clients.
- Redis writes through schema-validating functions, with audit; declared
  schemas for the broker topics.
- Profile manager: five-profile limit, default profile, profile removal,
  UUID ids and avatar stored as a file.
- `./tv30` command to start the testbed, with TLS on port 44643.
- Proposal versions served under `/v<X.Y>`.
- Stack tests for the catalog, pairing, profiles, extension versions and
  edge credentials; `dev-host` scenario with the real modules.

## [1.4.0] - 2026-09-26

### Added

- Single-command start on a clean machine.
- Stack consolidated into six long-running containers, with a single route
  table at the edge gateway and a single Redis.
- Client class recorded in the signed credential.
- Version negotiation by `Accept-Version`.
- Common error format (C.3.2) on every failure.
- Users API (C.6.14) aligned with the standard, with platform state in
  Redis and the list of associated application origins kept by the
  platform.
- Configurable addresses and `dev-host` scenario.

### Changed

- `ccws` submodule renamed to `tv3ws`.

### Removed

- Direct access to the `tv3ws` port, now reachable only through the edge.

## [1.3.0] - 2026-07-13

### Added

- Docker Compose stack at the root (Redis, KrakenD gateways, MQTT broker,
  AoP, TV 3.0 WebServices and broadcaster), with images published on
  Docker Hub and versioned `.env.example`.
- Users state in Redis and profile creation form following ABNT NBR 25608.
- Startup check of required environment variables.
- Single Swagger interface for both gateways.
- Documentation site on Jekyll for GitHub Pages.

### Removed

- PM2 ecosystem and hybrid start scripts.
- `sepe`, `eduplay` and `utils` submodules.

## [1.2.0] - 2026-03-25

### Added

- SSDP discovery, application authorization, access token, HTTPS and PIN
  pairing in the TV 3.0 WebServices, with pairing pop-ups on the platform.
- `infra`, `aop` and `ccws` submodules, each in its own repository; `aop`
  and `ccws` are forks of GingaDistrib.
- `ARCHITECTURE.md`.

### Removed

- `ginga` submodule (GingaDistrib).

## [1.1.0] - 2025-11-11

### Added

- TV30 monorepo, aggregating the components as submodules: GingaDistrib
  (`ginga`, with the AoP, the CC WebServices and the MQTT broker),
  BcastService (`bcast`, with the broadcaster applications and streams),
  TV30-Utils (`utils`, with the MQTT topic explorer and the remote device
  simulator), `eduplay` and `sepe`.
- Profile creation following ABNT NBR 25608.
- New Remote Devices API routes.
- AoP restructured into receiver display, profile chooser, profile manager,
  Application Catalog and Bootstrap Application screens, with the
  application started in the graphics layer, the player lifecycle and key
  events dispatched to the application.

### Removed

- Lua Ginga scheduler and NCL 360 applications.

## [1.0.0] - 2025-08-25

Version shown at SET Expo 2025.

### Added

- Sensory effects routes in the CC WebServices, compatible with the sensory
  effect presentation engine (`sepe` submodule).
- Demonstration broadcaster applications with light and aroma effects and
  the Eduplay quiz (`eduplay` submodule).
- Local HLS player for the broadcaster applications.
- PM2 ecosystem files per operating system.

## [0.2.0] - 2025-06-09

### Added

- AoP simulator component and broadcaster Bootstrap Application simulator.
- Broadcaster applications component with video streaming.
- TV 3.0 WebServices migrated to TypeScript, with a common core and a basic
  remote device manager.

### Removed

- First DTV+ interface component, replaced by the AoP simulator.

## [0.1.0] - 2025-04-14

### Added

- GingaDistrib (Ginga Distributed Framework): TV 3.0 receiver components as
  MQTT-based microservices, started by a PM2 ecosystem.
- HTML application simulating the app-based DTV+ interface.
- Lua Ginga scheduler for the application state.
- Node.js CC WebServices APIs, with user data.
- MQTT topic explorer and remote device simulator.
- NCL 360 application.

[Unreleased]: https://github.com/multisens/TV30/compare/v1.7.0...HEAD
[1.7.0]: https://github.com/multisens/TV30/compare/v1.6.0...v1.7.0
[1.6.0]: https://github.com/multisens/TV30/compare/v1.5.0...v1.6.0
[1.5.0]: https://github.com/multisens/TV30/compare/v1.4.0...v1.5.0
[1.4.0]: https://github.com/multisens/TV30/compare/v1.3.0...v1.4.0
[1.3.0]: https://github.com/multisens/TV30/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/multisens/TV30/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/multisens/TV30/releases/tag/v1.1.0
[1.0.0]: https://github.com/multisens/GingaDistrib/compare/v0.2.0...v1.0.0
[0.2.0]: https://github.com/multisens/GingaDistrib/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/multisens/GingaDistrib/releases/tag/v0.1.0
