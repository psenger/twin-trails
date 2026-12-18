import SwiftUI
import TwinTrailsEngine

public struct HelpView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedSection: HelpSection = .overview

    private enum HelpSection: String, CaseIterable, Identifiable {
        case overview = "Overview & Turn Loop"
        case pilgrim = "The Pilgrim"
        case merchant = "The Merchant"
        case artist = "The Artist"
        case waves = "Wave Tiles & Onsen"
        case scoring = "Endgame & Scoring"
        var id: String { rawValue }
    }

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                SVGAssetView(.iconCompass).frame(width: 28, height: 28)
                Text("Twin Trails — Illustrated Rules & Guide")
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundStyle(TwinTrailsTheme.sumiInk)
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .tint(TwinTrailsTheme.purplePrimary)
                    .keyboardShortcut(.escape, modifiers: [])
            }
            .padding(16)
            .background(TwinTrailsTheme.cardSurface)

            Divider()

            HStack(spacing: 0) {
                // Sidebar
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(HelpSection.allCases) { section in
                        Button {
                            selectedSection = section
                        } label: {
                            HStack {
                                Text(section.rawValue)
                                    .font(.subheadline.weight(selectedSection == section ? .bold : .regular))
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                selectedSection == section ? TwinTrailsTheme.purpleLight : .clear,
                                in: RoundedRectangle(cornerRadius: 8)
                            )
                            .foregroundStyle(selectedSection == section ? TwinTrailsTheme.purplePrimary : TwinTrailsTheme.sumiInk)
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }
                .padding(12)
                .frame(width: 200)
                .background(TwinTrailsTheme.washiBackground)

                Divider()

                // Content
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        sectionContent
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(TwinTrailsTheme.cardSurface)
            }
        }
        .frame(width: 780, height: 560)
    }

    @ViewBuilder
    private var sectionContent: some View {
        switch selectedSection {
        case .overview:
            Text("Overview & The 3-Die Draft")
                .font(.title2.bold())
            Text("Each player guides three characters—the Pilgrim, the Merchant, and the Artist—across three overlapping layers of Twin Trails Island. Whenever any single character completes their journey, the current 3-die turn finishes and the traveler with the highest combined Faith, Commerce, and Culture points wins.")
                .foregroundStyle(TwinTrailsTheme.sumiInk)

            HStack(spacing: 18) {
                VStack {
                    SVGAssetView(.diePilgrim2).frame(width: 56, height: 56)
                    Text("Pilgrim Die").font(.caption.bold())
                }
                VStack {
                    SVGAssetView(.dieMerchant3).frame(width: 56, height: 56)
                    Text("Merchant Die").font(.caption.bold())
                }
                VStack {
                    SVGAssetView(.dieArtist1).frame(width: 56, height: 56)
                    Text("Artist Die").font(.caption.bold())
                }
            }
            .padding(.vertical, 6)

            ruleBullets([
                "1. Roll: The active player rolls all 3 wooden dice (faces: 1, 1, 2, 2, 3, 3).",
                "2. 1st Pick: Active player drafts 1 die, moves their matching meeple exact steps, and optionally resolves the space.",
                "3. 2nd Pick: Pass the Mac to the opponent, who drafts 1 of the 2 remaining dice and moves.",
                "4. 3rd Pick: Active player uses the final remaining die.",
                "5. Pass Dice: Control passes to the other player as the new active roller.",
                "Universal Rules: Move only your own meeples exact distance (no backtracking within a move). Space effects are optional, except mandatory 10-coin Gold Slab conversions."
            ])

        case .pilgrim:
            HStack(spacing: 12) {
                SVGAssetView(.meeplePurplePilgrim).frame(width: 44, height: 44)
                Text("The Pilgrim — Outer Coastal Loop")
                    .font(.title2.bold())
            }
            Text("The Pilgrim travels clockwise around the 24-space coastal ring. Occupied spaces count as 1 step when passing through, but if your final step lands on an occupied space, you immediately skip clockwise to the next unoccupied space and resolve it instead.")

            iconRow(.iconTemple, "Temple", "Advance your Temple Viewing peg 1 step (1–9). Reaching 9 triggers endgame.")
            iconRow(.iconGarden, "Garden", "Advance your Garden Viewing peg 1 step (1–6). Reaching 6 triggers endgame.")
            iconRow(.wareKimono, "Coastal Town", "Collect coins equal to that town's Boutique value (2, 3, or 4) without touching Wares.")
            iconRow(.tokenHotSpring, "Hot Spring", "Take the Hot Spring token from the board or opponent (usable on a future turn).")
            iconRow(.iconSeashore, "Seashore", "Claim 1 unclaimed Wave tile from the board, or steal 1 from your opponent if all 3 are claimed.")

        case .merchant:
            HStack(spacing: 12) {
                SVGAssetView(.meepleGreenMerchant).frame(width: 44, height: 44)
                Text("The Merchant — Orange Trade Network")
                    .font(.title2.bold())
            }
            Text("The Merchant moves along connected orange trade roads (1 segment = 1 step). Mountain Towns hold both Merchants at once. Coastal Towns hold at most 1 meeple total—you cannot end on an occupied Coastal Town, though you may pass through one if a legal onward orange road exists.")

            iconRow(.iconMountainTown, "Mountain Towns (2, 3, 4)", "Draw blind Wares equal to the town's number (+1 with Robust Merchant), keep up to 5 Wares (6 with Robust), and return the rest to the bag.")
            HStack(spacing: 12) {
                SVGAssetView(.wareKimono).frame(width: 32, height: 32)
                SVGAssetView(.warePottery).frame(width: 32, height: 32)
                SVGAssetView(.wareDoll).frame(width: 32, height: 32)
                SVGAssetView(.wareFan).frame(width: 32, height: 32)
                Text("26 Wares in bag: 5 Kimono, 6 Pottery, 7 Doll, 8 Fan.")
                    .font(.caption)
                    .foregroundStyle(TwinTrailsTheme.mutedInk)
            }
            iconRow(.tokenGoldSlab, "Selling & Mandatory Gold Slabs", "At a Coastal Town, sell any number of matching Wares for Quantity × Boutique Value coins (+1/Ware with Crafty). Whenever you reach 10+ coins, immediately exchange every 10 coins for a Gold Slab (5 → 10 → 18 → 26 → 35 → 45 VP). Filling the 6th slot triggers endgame.")

        case .artist:
            HStack(spacing: 12) {
                SVGAssetView(.meeplePurpleArtist).frame(width: 44, height: 44)
                Text("The Artist — 8 Bordered Landscape Regions")
                    .font(.title2.bold())
            }
            Text("The Artist moves across shared region borders (corner-only vertex contact does not count as adjacent). Both Artists may share the same region. After moving, choose either Paint OR Gift—never both.")

            HStack(spacing: 12) {
                SVGAssetView(.landscapeMountain).frame(width: 34, height: 34)
                SVGAssetView(.landscapeWaterfall).frame(width: 34, height: 34)
                SVGAssetView(.landscapeBamboo).frame(width: 34, height: 34)
                SVGAssetView(.landscapeMoon).frame(width: 34, height: 34)
                SVGAssetView(.paintingBack).frame(width: 34, height: 34)
            }

            ruleBullets([
                "Paint: Count all other meeples (opponent's Artist, both Merchants, both Pilgrims) inside your region or on any space bordering it (+1 with Proficient Artist). Flip that many face-down Painting tiles face up in strict reading order (top row left-to-right, then bottom row).",
                "Gift: Check your first face-up Painting tile in reading order. If its landscape matches your ending region, remove it to uncover the Victory Point value underneath! Removing your 10th tile triggers endgame.",
                "Inspired Artist Wave: Gift sequential face-up tiles matching any regions you started in, passed through, or ended in during that move (up to 1 gift per visited region)."
            ])

        case .waves:
            Text("Wave Tiles & Hot Spring Token")
                .font(.title2.bold())
            iconRow(.tokenHotSpring, "Hot Spring Repeat Rule", "Cannot be spent on the same turn you take it. On any future turn, immediately after resolving any die, return the Hot Spring token to the board to repeat that exact die's movement and space action with the same character without rerolling.")

            Divider()

            ForEach(WaveTilePower.allCases, id: \.self) { power in
                iconRow(SVGAssetName.wave(power), power.title, power.summary)
            }

        case .scoring:
            Text("Endgame Trigger & Final Scoring")
                .font(.title2.bold())
            Text("The endgame triggers the instant either player reaches Temple 9, Garden 6, 6 Gold Slabs, or 10 Gifted Paintings. Always finish all remaining picks (and any eligible Hot Spring bonus action) in the current 3-die turn—then tally final Victory Points:")

            ruleBullets([
                "Faith Points (Pilgrim): Temple Track × Garden Track (maximum 9 × 6 = 54 VP).",
                "Commerce Points (Merchant): The single value above your rightmost Gold Slab (5, 10, 18, 26, 35, or 45 VP; 0 if none).",
                "Culture Points (Artist): Highest Victory Point value uncovered on your Artist board (1, 3, 6, 10, 14, 18, 23, 28, 34, up to 40 VP).",
                "Zero-Point Items: Leftover coins, unsold Wares, and ungifted Painting tiles score 0 VP.",
                "Tiebreaker: Highest leftover coins wins; if still tied, victory is shared."
            ])
        }
    }

    private func iconRow(_ asset: SVGAssetName, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            SVGAssetView(asset).frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold()).foregroundStyle(TwinTrailsTheme.sumiInk)
                Text(detail).font(.subheadline).foregroundStyle(TwinTrailsTheme.mutedInk)
            }
        }
    }

    private func ruleBullets(_ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { line in
                HStack(alignment: .top, spacing: 8) {
                    Text("•").bold().foregroundStyle(TwinTrailsTheme.vermilion)
                    Text(line).font(.subheadline).foregroundStyle(TwinTrailsTheme.sumiInk)
                }
            }
        }
    }
}
