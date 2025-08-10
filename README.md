# NextMetal macOS App

This repository contains a small macOS application written in Swift. The code
is organised with a lightweight service layer that isolates network operations
from the rest of the application logic.

## Networking Architecture

The `Services` folder includes two files that work together to provide API
access:

- `APIClient.swift` – A reusable HTTP client responsible for building requests
  and decoding server responses.
- `CoreAPI.swift` – A higher level wrapper that exposes app‑specific API calls
  such as user authentication and profile retrieval.

### APIClient

`APIClient` provides generic `get` and `post` helpers. It manages a
`URLSession`, configures default headers and handles basic error validation.
Authentication is handled transparently: whenever a JWT token is available via
`CoreAPI.jwt`, it is attached to outgoing requests.

```swift
let user: AppUser = try await APIClient.shared.get("/api/core/profile")
```

### CoreAPI

`CoreAPI` uses `APIClient.shared` internally to implement domain‑specific
operations. It stores the authentication token securely in the Keychain and
provides static methods for login, profile queries and logout.

```swift
let currentUser = try await CoreAPI.login(email: "john@doe.com", password: "1234")
let profile     = try await CoreAPI.profile()
```

### Authentication & API Keys

`CoreAPI.login` authenticates a user with an e‑mail and password. The returned
JWT is persisted in the Keychain so that subsequent runs can reuse it. Many
requests also require an API key; `CoreAPI.ensureAPIKey()` fetches an existing
key or creates a new one and stores it alongside the token. `APIClient` then
automatically adds both the `Authorization` and `X-API-Key` headers to every
request.

```swift
let user   = try await CoreAPI.login(email: "john@doe.com", password: "1234")
let apiKey = try await CoreAPI.ensureAPIKey()
```

### Requesting API Data & Submitting Reports

Higher‑level helpers wrap server endpoints. For example, `CoreAPI.images()`
retrieves available Docker images, while `CoreAPI.submitMiningReport(event:image:)`
collects a host snapshot and posts mining activity back to the server.

```swift
let images = try await CoreAPI.images()
await CoreAPI.submitMiningReport(event: "mined", image: "ubuntu:latest")
```

### Reusable Design

Separating the low‑level `APIClient` from the higher‑level `CoreAPI` keeps the
network layer modular. Additional features can create their own wrappers that
reuse `APIClient` for HTTP handling. View models depend only on `CoreAPI`
methods, allowing them to remain unaware of request details and facilitating
unit testing or future API changes.

## Design & MVVM

The user interface is built with SwiftUI and follows an MVVM architecture. View
models expose state through `@Published` properties and invoke `CoreAPI` to
perform network work. Views observe these objects so UI elements stay in sync
with the underlying data.

- **AuthViewModel** drives `LoginView`, handling credential submission and the
  remember‑me toggle.
- **DockerViewModel** loads the remote catalogue and manages local containers;
  `DockerView` displays each image and updates when containers start or stop.
- **ProfileViewModel** uses `CoreAPI.profile()` to populate user details that
  `ProfileView` renders and refreshes as they change.

## Update Server Requirements

To allow the macOS client to check for new versions, host a small web service:

- **`GET /latest.json`** → returns JSON with the newest version and DMG URL

```json
{ "version": "1.2.3", "url": "https://example.com/NextMetal-1.2.3.dmg" }
```

- **DMG file** → served at the `url` provided in the JSON response.

The app compares the `version` value against its bundle version and, when
newer, downloads and launches the DMG to start the installer.
