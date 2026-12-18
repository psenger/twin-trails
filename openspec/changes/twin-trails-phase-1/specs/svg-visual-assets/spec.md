# Spec Delta

## Purpose

Defines the original Japanese-inspired SVG artwork library covering all Twin Trails game components and board iconography, along with crisp native rendering on macOS.

## ADDED Requirements

### Requirement: Original Japanese-inspired board and token SVG library
The system SHALL bundle original, hand-crafted SVG artwork in a cohesive Japanese woodblock-inspired palette for the island board backdrop, all board space icons, Purple and Green character meeples, character dice faces, Ware and Boutique tokens, Landscape and Painting tiles, all six Wave tile powers, Hot Spring token, Coins, and Gold Slabs.

#### Scenario: All game components resolve bundled SVG assets
- **WHEN** the application loads the board, character mats, dice tray, tokens, and help views
- **THEN** every board layer, meeple (Pilgrim, Merchant, Artist), die face (1–3), Ware (Kimono, Pottery, Doll, Fan), Landscape (Mountain, Waterfall, Bamboo, Moon), Wave tile, Coin (1 and 5), Gold Slab, Hot Spring, and station icon (Temple, Garden, Seashore, Mountain Town, Compass) renders a bundled original SVG asset with no missing placeholders

### Requirement: Distinct visual accessibility across player colors and layers
The system SHALL distinguish Purple and Green components by both color palette and silhouette/marker accents, and visually separate the coastal Pilgrim loop, interior orange Merchant trade network, and bordered Artist landscape regions so the board remains legible at standard macOS window sizes.

#### Scenario: Legible vector scaling on Retina displays
- **WHEN** the user resizes the macOS application window across standard desktop resolutions
- **THEN** all SVG assets scale smoothly without raster pixelation while keeping meeples, tokens, and legal move highlights visually distinguishable
