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

- The Ginga-NCL engine and its Player run in the testbed (`ginga-ncl`
  submodule). An NCL application of the BALD (`TV30-Ginga-NCL`) is launched
  like an HTML5 one: the graphics layer opens the Player, and the engine runs
  the document of the entry point and follows each change of application and
  of service.
- Example service 1004, with an NCL application delivered by the carousel.
  Its color keys show and hide a caption, start and stop a node on a remote
  device of the `ncl-360-vr` class and a wind `<effect>`, and raise the
  intensity of the wind.
- The Player of the NCL engine is served on the origin of the NCL application,
  with the key bridge, starts without a click and lets the video show through.
  A BACK the NCL document does not take ends the application, as a Back an
  HTML5 application does not cancel.
- The frames of the TV layers allow autoplay, so application media plays with
  sound.
- Broker schema keys may have levels after `#` (`a/#/b`), with a schema for
  each topic the NCL engine and its Player publish.
- The NCL engine keeps the nodes of the document of the running application
  in `app:doc-nodes:{serviceContextId}`, from the node inventory it publishes,
  through the new `tv30_doc_nodes_*` functions.
- The Remote Device Manager of Ginga-NCL (A.3.20), in `aop-cc`, for API
  versions 2.0 and 100.0: it gives the NCL engine the available devices of each
  class, in availability order, before the document starts; sends the node
  metadata and the actions on a copy of a node to its device and reports its
  transitions to the engine (Tables A.31 to A.34); asks each device its screen
  sizes (Tables C.78 and C.79), which the settings node shows as the
  `<class_id>` group (Table A.19). In 100.0 it talks in the communication
  session of the running NCL application.
- `tv3ws` relays the messages and the registrations of the remote devices of
  every class, and the `remote-device` events, also in 2.0, on
  `aop/remote-devices/<class>/...`.
- The `<effect>` elements of an NCL application reach the sensory effect
  renderers through `aop-sensory-effect-manager` (A.3.19, A.4.8): the engine
  publishes each action on `aop/<sid>/<appId>/doc/effects`, and the manager
  takes it to every connected renderer of the type at the position of the
  effect, local or remote, with the `id` of the element as `nodeId`. A
  renderer that comes during the effect enters it in its state; one that
  aborts leaves it. A C.6.16.3 command on a type an `<effect>` runs on gets
  error 200, and an `<effect>` leaves out the renderers a command runs on.
- The `docker-compose.tv30.yml` of `ginga-ncl` (`make up TV30=1`) runs the
  engine of a working copy of that repository inside the testbed, in place of
  `ncl-engine`.

### Changed

- The NCL engine places a node only on the devices that present its type, and
  each copy of a node carries the id of its device (`deviceId`), also in
  `app:doc-nodes:{serviceContextId}`; it takes a report on a copy only from its
  device. The NCL Player leaves out the nodes of a remote device.
- The notice that `tv3ws` started with no registration of a version moved to
  `aop/remote-devices/cleared`.
- `session:current-app` also keeps the `appType` and the `entryPointUrl` of
  the running application.
- The nodes of `app:doc-nodes:{serviceContextId}` carry the `src` of a media
  node, and its `mimeType` and `device` only where the node has them; `device`
  is the value of the `device` property of the node.
- The `location` of each type in `RENDERER_TYPES` of the
  `sensory-effect-renderer-sim` is an NCL 3D location (`x:y:z`) or an
  (inter)cardinal coordinate, as Table A.45 gives it; the defaults are
  `LightType:center:*:front:500,WindType:N:1000`.
- `tv3ws` refuses to start when `TV30_TLS_DIR` is set and its key or
  certificate cannot be read, instead of falling back to `HTTPS_KEY` and
  `HTTPS_CERT`.

### Removed

- The node bridge of `tv3ws` 2.0, which bound a node to the device named by
  its handle; the Remote Device Manager of `aop-cc` takes its place.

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

[Unreleased]: https://github.com/multisens/TV30/compare/v1.9.1...HEAD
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
