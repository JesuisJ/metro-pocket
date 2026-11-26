# Métro Pocket

> 🚧 **Work in progress — no app code yet.** This repository currently contains planning documents only.

Métro Pocket is a retro LCD-green pixel companion that tells you **the last ride home** and **when to leave**, using real Paris / Île-de-France transit data. A small original pixel monster (working name *Mochi*) reacts to how much time you have left.

*Métro Pocket est un compagnon pixel rétro (écran LCD vert) qui indique le dernier trajet pour rentrer chez soi et l'heure de départ conseillée, à partir des données réelles d'Île-de-France Mobilités.*

## Goals

- **Five native apps**, one per OS. No shared web view, Electron or Flutter UI.
- **Real transit data first.** DEMO mode is always clearly labelled, and unverified data is never shown as fact.
- **French / English**, three screens (Setup, Main, Route detail).

## Platforms

| OS | Language | UI | Status |
|---|---|---|---|
| macOS | Swift | SwiftUI | Not started |
| iOS | Swift | SwiftUI | Not started |
| Android | Kotlin | Jetpack Compose | Not started |
| Linux | C | GTK 4 / CMake | Not started |
| Windows | C# | WinUI 3 | Not started |

## Repository layout (planned)

```
apps/{macos,ios,android,linux,windows}/   native apps
shared/{assets,design-tokens,translations,api-contracts,test-fixtures}/
docs/                                      product, design, architecture, roadmap, AI log
```

Shared folders contain assets, specs and test data only. No UI code is shared between platforms.

## Documentation

- [Product requirements](docs/PRD.md)
- [Design specification](docs/DESIGN.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Roadmap](docs/ROADMAP.md)
- [AI workflow log](docs/AI_WORKFLOW.md)
- [Test report](docs/TEST_REPORT.md)
- [Transit API research](docs/API_RESEARCH.md)

## Configuration

Copy `.env.example` to `.env` and add your own PRIM API key. `.env` is git-ignored. Never commit keys, home addresses or location data.

## How this project is built

This is an AI-delegation exercise. A human Product Owner makes product decisions and reviews results. Claude Code writes, builds, tests and documents all code. See [docs/AI_WORKFLOW.md](docs/AI_WORKFLOW.md).

## Data sources

Planned: [Île-de-France Mobilités PRIM](https://prim.iledefrance-mobilites.fr/) (Navitia journeys / places / departures, Prochains Passages). See [docs/API_RESEARCH.md](docs/API_RESEARCH.md). No real API request has been made yet.

Transit data © Île-de-France Mobilités, provided under its own licence (Licence Mobilités / per-API terms). The attribution wording is still to be confirmed.

## License

Code and documentation: [MIT](LICENSE). The MIT licence does **not** cover third-party transit data.
