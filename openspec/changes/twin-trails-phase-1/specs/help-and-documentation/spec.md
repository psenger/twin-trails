# Spec Delta

## Purpose

Defines the in-app illustrated rules and quick-reference help viewer as well as the illustrated project README and supporting documentation visual assets.

## ADDED Requirements

### Requirement: In-app illustrated Help and Rules viewer
The system SHALL provide an in-app Help & Rules sheet or window accessible from both the setup screen and during an active match without resetting or losing game progress.

#### Scenario: Consulting rules mid-match
- **WHEN** a player opens Help during an active turn
- **THEN** the application displays organized rules sections (Overview, 3-Die Draft, Pilgrim, Merchant, Artist, Wave Tiles, Hot Spring, Endgame & Scoring) illustrated with the project's SVG assets, and closing Help returns directly to the exact paused game state

### Requirement: Illustrated project README and documentation assets
The system SHALL provide a complete `README.md` accompanied by dedicated SVG documentation assets in `docs/assets/` covering the game's theme, rules summary, controls, Phase 1 / Phase 2 roadmap, and macOS build and test instructions.

#### Scenario: Repository README renders complete project documentation
- **WHEN** a user opens `README.md` in a Markdown viewer or on GitHub
- **THEN** all referenced documentation assets exist at relative paths under `docs/assets/`, and the document accurately describes how to build, test, and play Twin Trails on macOS
