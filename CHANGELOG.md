# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Entries cover the testbed as a whole, including changes delivered through the
`tv3ws`, `infra`, `aop-shell`, `aop-cc`, `bcast-sim` and `ginga-ncl`
submodules. Up to 1.0.0 the testbed lived in a single repository, GingaDistrib
(Ginga Distributed Framework). From 1.1.0 the TV30 monorepo aggregates the
components, and GingaDistrib remains the home of the AoP and the CC
WebServices until 1.2.0, when `aop-shell` and `tv3ws` are forked from it.

## [Unreleased]

### Added

- Published images of the Ginga-NCL engine and its Player
  (`tv30-ncl-engine`, `tv30-ncl-player`): the default installation starts
  both without building them.
- State of the 73 Ginga-NCL units in the units map of the documentation,
  with what is missing in the partial ones.
- Service Guide of each service in the emission folder (`sg.json`; ATSC A/332,
  5.2.2; ABNT NBR 25602, Annex D), with a schedule that repeats every day. It
  does not reach the receiver yet: only the export has it.
- `npm run export-emission`, in `bcast-sim`, writes the complete tables and
  fragments of an emission folder, as the receiver gets them.
- Events in the DASH streams of `bcast-sim`, declared per service in the
  emission folder: in the MPD (`mpd.json`) and inband (`emsg.json`), repeated
  on every loop (ISO/IEC 23009-1, 5.10). Example services 1001 and 1004 have
  them.
- Private bases of each DTV service (7.11): one by default and one for each
  Application Context ID, opened on tuning and closed on leaving the service,
  when only the persisted applications stay.
- NCL editing commands carried by the DASH stream (A.3.22.2) run at their
  instant: they open, activate, save and close the private bases of the
  service, add, start, stop and remove its applications, and change an NCL
  document, on screen or not. A document started with a `startTime` already past
  opens where it would be by now. An NCL document added to the base can be
  shown by a `<media>` added to the one on screen. The changed document is the
  one that opens when the application comes back, until a new version of the
  original arrives. The commands for the bases
  of the `<head>` are refused.

### Changed

- The emission folder of `bcast-sim` has one file per LLS table and SLS
  fragment, with the names of the standard and only the fields the author
  decides; the simulator fills the derived ones and refuses them when
  written. What only the simulation has is in `simulacao.json`. A folder in
  the previous format is refused; `npm run migrate` converts it.
- `CACHE_TOTAL_BYTES` also counts the private data of the profiles. Above it
  leave, by the oldest last access, the cache of a service, then a persisted
  application, then the private data of a profile in a service (10.3.3).
- Broadcaster applications get the media events as two `CustomEvent`s on their
  document: `media-player`, with the playback events of C.6.6.4, and
  `dash-stream`, with the DASH events of C.6.6.9 at their start time. They
  replace `timeupdate` and `stream_event`; the media time is now in
  milliseconds.

## [1.10.0] - 2026-12-19

### Added

- NCL applications (`TV30-Ginga-NCL` in the BALD) run on the Ginga-NCL engine
  and its Player (`ginga-ncl` submodule): the Player opens in the graphics
  layer, on the origin of the application, and takes the keys of the shell;
  the engine follows each change of application and of service. A BACK the
  document does not take ends the application.
- Example service 1004, with an NCL application that uses a remote device of
  the `ncl-360-vr` class and a wind `<effect>` on its color keys.
- Remote Device Manager of Ginga-NCL (A.3.20) in `aop-cc`, in API versions 2.0
  and 100.0; `tv3ws` relays the remote devices of every class to it.
- `<effect>` elements of an NCL application reach, through the sensory effect
  manager, every renderer of their type at their position; a C.6.16.3 command
  on a renderer an `<effect>` holds gets error 200.
- Broker schema keys with levels after `#` (`a/#/b`).
- `make up TV30=1` in `ginga-ncl` runs a working copy of the engine inside the
  testbed.

### Changed

- The frames of the TV layers allow autoplay, so application media plays with
  sound.
- `RENDERER_TYPES` of the simulated renderer takes the locations of Table A.45;
  the defaults are `LightType:center:*:front:500,WindType:N:1000`.

### Removed

- The node bridge of `tv3ws` 2.0; the Remote Device Manager takes its place.

### Fixed

- `tv3ws` refuses to start when the TLS material of `TV30_TLS_DIR` cannot be
  read, instead of falling back to `HTTPS_KEY` and `HTTPS_CERT`.

## [1.9.1] - 2026-12-09

### Fixed

- Error 106 to a non-local client with an expired access token on routes for
  local clients only.

## [1.9.0] - 2026-12-08

### Added

- Authorization history menu (C.4.2.2) in the shell: block, unblock and remove
  each client, shown by its display-name.

### Changed

- Application Catalog computed by `aop-cc`, with the order and the grouping of
  its items; the shell only shows it.
- Media of the tuned service published by `aop-cc`, which serves the MPD on the
  object proxy.
- Remote sensory effect renderer addressed in the messages of A.4.8.2.
- Communication sessions (C.6.15) in place of the communication pair in API
  version 100.0, set by `MAX_SESSIONS_PER_DEVICE` and `SESSION_SUSPENSION_MS`.
- Sensory effect manager holds its own session with a remote renderer of API
  version 100.0; a renderer that blocks it leaves the list.
- Shell rewritten as a React single-page application, with each screen at the
  URL of the component it implements.

### Removed

- The `paired` field of the listing of remote devices in API version 100.0.

### Fixed

- The HTTP and HTTPS ports of tv3ws answer only the edge: any other container
  of the stack is refused.

## [1.8.0] - 2026-12-03

### Added

- `CHANGELOG.md`, from GingaDistrib to 1.7.0, with version tags.
- Sensory Effects API (C.6.16) on a sensory effect manager in `aop-cc`, with
  local and remote renderers, and a simulated local renderer in the
  `sensory-effects` compose profile.
- Platform capabilities and application signaling kept in Redis by `aop-cc`.
- Discovery `/manifest` answered by the edge; SSDP announcement also in IPv6.
- Edge routes served by the backend they name, so a component can serve its
  own routes.
- Avatar set in Redis.
- Back and Menu delivered to the interface layer, with a key bridge for
  component screens.

### Changed

- `README.md` aligned with the home page of the documentation site.
- Current profile and service session written by the shell and read by
  `tv3ws` from Redis.
- Broker refuses publications on topics without a schema.
- Broadband applications receive every HTTP method through the object proxy;
  broadcast origins answer the CORS preflight.
- Receiver certificate generated by the edge on start.
- `./tv30 down` stops every compose profile.

### Fixed

- Current user (C.6.14.3) answered only when visible to the current service.
- Pairing attempt ends with its pop-up.

### Removed

- `ARCHITECTURE.md`, replaced by the architecture page of the documentation
  site.
- `preflight`, `tls-init`, `sysctl-init` and `userfiles-seed` services, and
  the `user-files` folder.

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

[Unreleased]: https://github.com/multisens/TV30/compare/v1.10.0...HEAD
[1.10.0]: https://github.com/multisens/TV30/compare/v1.9.1...v1.10.0
[1.9.1]: https://github.com/multisens/TV30/compare/v1.9.0...v1.9.1
[1.9.0]: https://github.com/multisens/TV30/compare/v1.8.0...v1.9.0
[1.8.0]: https://github.com/multisens/TV30/compare/v1.7.0...v1.8.0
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
