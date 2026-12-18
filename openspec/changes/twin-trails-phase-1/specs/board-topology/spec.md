# Spec Delta

## Purpose

Defines the three-layer Japanese-inspired island board topology, node-to-region adjacency graph, component inventories, and initial match setup for Twin Trails.

## ADDED Requirements

### Requirement: Three-layer island board graph
The system SHALL define a balanced original island board containing three superimposed movement layers sharing physical intersection nodes: a clockwise coastal perimeter loop, an interior orange trade network, and eight enclosed landscape regions.

#### Scenario: Coastal loop forms a closed clockwise ring
- **WHEN** the board topology is loaded
- **THEN** every outer coastal space has exactly one clockwise successor forming a single closed cycle containing Temple spaces, Garden spaces, a Hot Spring space, Seashore spaces, and exactly 8 Coastal Towns

#### Scenario: Orange trade network connects interior and coastal towns
- **WHEN** the board topology is loaded
- **THEN** exactly 4 interior Mountain Towns (labeled with draw values 2, 3, or 4) and the 8 Coastal Towns are linked by bidirectional orange trade route edges, and adjacent Coastal Towns without a direct orange edge are not directly traversable by a Merchant

#### Scenario: Interior is partitioned into 8 bordered landscape regions
- **WHEN** the board topology is loaded
- **THEN** the interior consists of exactly 8 polygonal landscape regions (2 Mountain, 2 Waterfall, 2 Bamboo, and 2 Moon), and two regions are marked adjacent if and only if they share a border edge rather than meeting only at a single vertex

### Requirement: Deterministic node-to-region border incidence
The system SHALL map every outer coastal space, Coastal Town, and interior Mountain Town to the exact set of landscape regions whose boundary touches that node.

#### Scenario: Bordering nodes report all touching regions
- **WHEN** a Coastal Town or Mountain Town lies on the boundary of two or more landscape regions
- **THEN** the board topology reports that node as bordering every touching region so Artist Paint counts include meeples on that node for each touching region

#### Scenario: Non-touching nodes are excluded from region borders
- **WHEN** a node does not lie on the boundary of a given landscape region
- **THEN** the board topology excludes that node from the region's border set

### Requirement: Symmetrical player starting positions and first player
The system SHALL define two opposite starting halves on the island—one bearing the Compass marker and one opposite—each containing dedicated starting spaces for the Pilgrim, Merchant, and Artist meeples.

#### Scenario: Initial meeple placement on opposite halves
- **WHEN** a new match is initialized for Purple and Green players
- **THEN** each player's Pilgrim, Merchant, and Artist meeples are placed on their half's matching character starting spaces, and the player assigned to the Compass side becomes the first active player

### Requirement: Complete base component inventory and setup
The system SHALL initialize every match with the complete 2-player component supply and randomized setup state matching the game rules.

#### Scenario: Shared supply initialization
- **WHEN** a new match is set up with Wave tiles enabled
- **THEN** the Ware bag contains exactly 26 Wares (5 Kimono, 6 Pottery, 7 Doll, 8 Fan), the 8 Boutique tokens (each showing 1 Ware type and a coin value of 2, 3, or 4) are placed face up one per Coastal Town, the Hot Spring token is placed on the Hot Spring space, 12 Gold Slabs and bank coins are available, and the 3 double-sided Wave tiles are placed on the 3 Wave slots on their configured sides

#### Scenario: Shared supply initialization with Wave tiles disabled
- **WHEN** a new match is set up with Wave tiles disabled
- **THEN** all base supply components are initialized identically except the 3 Wave slots remain empty and no Wave tiles are placed on the board

#### Scenario: Per-player mat and painting tile initialization
- **WHEN** a new match is set up
- **THEN** each player starts with Temple Viewing peg at 1 (range 1–9), Garden Viewing peg at 1 (range 1–6), 0 coins, 0 Wares, 0 Gold Slabs, and 10 face-down shuffled Painting tiles filling their 2×5 Artist grid (Purple: 3 Moon, 3 Waterfall, 2 Mountain, 2 Bamboo; Green: 2 Moon, 2 Waterfall, 3 Mountain, 3 Bamboo)
