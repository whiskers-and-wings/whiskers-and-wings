import Foundation

/// Subtle, optional Wingspan-inspired companion traits that stay 100% deterministic.
/// Players can toggle perks off in Settings (`companionPerksEnabled = false`) for pure Classic rules.
public enum CompanionTrait: String, CaseIterable, Codable, Hashable, Sendable {
    case extraCeilingShot
    case fasterFireball
    case bankShotMastery
    case avalancheBonus
    case wideCenterBucket
    case doublePeek

    public var title: String {
        switch self {
        case .extraCeilingShot: return "Steady Perch"
        case .fasterFireball: return "Quick Spark"
        case .bankShotMastery: return "Clever Ricochet"
        case .avalancheBonus: return "Cascade Leap"
        case .wideCenterBucket: return "Lucky Nest"
        case .doublePeek: return "Keen Lookout"
        }
    }

    public var summary: String {
        switch self {
        case .extraCeilingShot: return "+2 bonus shots each stage (+1 shot before first drop on ceiling levels)"
        case .fasterFireball: return "Beam charges in a 5-pop streak instead of 7 (or 14 bubbles)"
        case .bankShotMastery: return "+25% extra score bonus on bank-shot matches"
        case .avalancheBonus: return "+15% extra floating-drop avalanche points & 15-drop Bomb charge"
        case .wideCenterBucket: return "+25% bonus points in the center 250 basket"
        case .doublePeek: return "Peek 2 upcoming bubbles ahead in the launcher queue"
        }
    }

    public var shortBadge: String {
        switch self {
        case .extraCeilingShot: return "+2 Bonus Shots"
        case .fasterFireball: return "5-Streak Beam"
        case .bankShotMastery: return "+25% Bank Bonus"
        case .avalancheBonus: return "+15% Drop Bonus"
        case .wideCenterBucket: return "+25% Center Basket"
        case .doublePeek: return "2-Bubble Peek"
        }
    }
}

public enum FactCategory: String, Codable, Hashable, Sendable {
    case behavior
    case perception
    case courtship
    case genderRoles
    case humanEvolution
    case anatomy

    public var label: String {
        switch self {
        case .behavior: return "Quirky Behavior"
        case .perception: return "Super Senses"
        case .courtship: return "Courtship & Song"
        case .genderRoles: return "Family & Roles"
        case .humanEvolution: return "Human Connection"
        case .anatomy: return "Clever Anatomy"
        }
    }
}

public struct AnimalFactNote: Equatable, Hashable, Codable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let category: FactCategory
    public let body: String

    public init(id: String, title: String, category: FactCategory, body: String) {
        self.id = id
        self.title = title
        self.category = category
        self.body = body
    }
}

/// Playable destination where a locked Sanctuary Visitor's unlock goal can be pursued.
public enum UnlockDestination: Equatable, Hashable, Codable, Sendable {
    case anyPlay
    case world(WorldTheme)
    case daily
    case endless

    public var buttonTitle: String {
        switch self {
        case .anyPlay: return "Play Next Stage"
        case let .world(world): return "Explore \(world.title)"
        case .daily: return "Play Daily Challenge"
        case .endless: return "Play Endless Arcade"
        }
    }
}

/// Specific, deterministic unlock goals that welcome collectible animals to the player's Sanctuary.
public enum UnlockGoal: Equatable, Hashable, Codable, Sendable {
    case starter
    case worldStars(world: WorldTheme, target: Int)
    case totalIceCracked(target: Int)
    case totalPops(target: Int)
    case totalBankShots(target: Int)
    case maxSingleDrop(target: Int)
    case maxBankShotsInRun(target: Int)
    case maxComboEver(target: Int)
    case stagesCleared(target: Int)
    case endlessHighScore(target: Int)
    case threeStarStages(target: Int)
    case maxLightningChain(target: Int)
    case totalLightningRows(target: Int)
    case centerBucketHits(target: Int)
    case totalFireballsUsed(target: Int)
    case dailyStreak(target: Int)

    public var description: String {
        switch self {
        case .starter:
            return "Sanctuary founding companion"
        case let .worldStars(world, target):
            return "Earn \(target) stars in \(world.title)"
        case let .totalIceCracked(target):
            return "Thaw \(target) Frosted Ice bubbles"
        case let .totalPops(target):
            return "Pop \(target) bubbles across any mode"
        case let .totalBankShots(target):
            return "Land \(target) bank-shot matches"
        case let .maxSingleDrop(target):
            return "Drop \(target)+ bubbles in one avalanche"
        case let .maxBankShotsInRun(target):
            return "Land \(target) bank-shot matches in one stage"
        case let .maxComboEver(target):
            return "Reach a \(target)x consecutive pop combo"
        case let .stagesCleared(target):
            return "Clear \(target) puzzle stages"
        case let .endlessHighScore(target):
            return "Score \(target)+ in Endless Arcade"
        case let .threeStarStages(target):
            return "Earn 3 stars on \(target) stages"
        case let .maxLightningChain(target):
            return "Chain \(target)+ Lightning rows in one shot"
        case let .totalLightningRows(target):
            return "Zap \(target) Lightning rows across any runs"
        case let .centerBucketHits(target):
            return "Drop \(target) bubbles into the center 250 basket"
        case let .totalFireballsUsed(target):
            return "Launch \(target) Column Beams"
        case let .dailyStreak(target):
            return "Reach a \(target)-day Daily Challenge streak"
        }
    }

    public func progress(for player: PlayerProgress, asOf dateKey: String? = nil) -> (current: Int, target: Int) {
        switch self {
        case .starter:
            return (1, 1)
        case let .worldStars(world, target):
            let stars = world.stageRange.reduce(0) { $0 + (player.stageRecords[$1]?.stars ?? 0) }
            return (min(stars, target), target)
        case let .totalIceCracked(target):
            return (min(player.stats.totalIceCracked, target), target)
        case let .totalPops(target):
            return (min(player.stats.totalPops, target), target)
        case let .totalBankShots(target):
            return (min(player.stats.totalBankShots, target), target)
        case let .maxSingleDrop(target):
            return (min(player.stats.maxSingleDrop, target), target)
        case let .maxBankShotsInRun(target):
            return (min(player.stats.maxBankShotsInRun, target), target)
        case let .maxComboEver(target):
            return (min(player.stats.maxComboEver, target), target)
        case let .stagesCleared(target):
            return (min(player.stageRecords.count, target), target)
        case let .endlessHighScore(target):
            return (min(player.endlessHighScore, target), target)
        case let .threeStarStages(target):
            let count = player.stageRecords.values.filter { $0.stars >= 3 }.count
            return (min(count, target), target)
        case let .maxLightningChain(target):
            return (min(player.stats.maxLightningChain, target), target)
        case let .totalLightningRows(target):
            return (min(player.stats.totalLightningRowsCleared, target), target)
        case let .centerBucketHits(target):
            return (min(player.stats.centerBucketHits, target), target)
        case let .totalFireballsUsed(target):
            return (min(player.stats.totalFireballsUsed, target), target)
        case let .dailyStreak(target):
            let streak = dateKey.map { player.activeDailyStreak(asOf: $0) } ?? player.dailyStreak
            return (min(streak, target), target)
        }
    }

    public var sourceHint: String {
        switch self {
        case .starter:
            return "Always welcoming visitors in your Sanctuary."
        case let .worldStars(world, _):
            return "Earned by replaying or clearing stages in \(world.title)."
        case .totalIceCracked:
            return "Frosted Ice first appears in Sunlit Cat Loft (Stage 14+) and Daily Challenge."
        case .totalPops, .totalBankShots, .maxSingleDrop, .maxBankShotsInRun, .maxComboEver, .centerBucketHits, .totalFireballsUsed:
            return "Tracks across Puzzle, Daily Challenge, and Endless Arcade."
        case .stagesCleared, .threeStarStages:
            return "Earned across any of the 30 Puzzle stages."
        case .endlessHighScore:
            return "Earned in Endless Arcade mode."
        case .maxLightningChain, .totalLightningRows:
            return "Lightning bubbles appear in Sunlit Cat Loft (Stage 16+), Songbird Canopy, and Daily Challenge."
        case .dailyStreak:
            return "Clear the Daily Challenge on consecutive calendar days."
        }
    }

    public var destination: UnlockDestination {
        switch self {
        case .starter, .totalPops, .totalBankShots, .maxSingleDrop, .maxBankShotsInRun,
             .maxComboEver, .stagesCleared, .threeStarStages, .centerBucketHits, .totalFireballsUsed:
            return .anyPlay
        case let .worldStars(world, _):
            return .world(world)
        case .totalIceCracked, .maxLightningChain, .totalLightningRows:
            return .world(.sunlitCatLoft)
        case .endlessHighScore:
            return .endless
        case .dailyStreak:
            return .daily
        }
    }

    public func isSatisfied(by player: PlayerProgress) -> Bool {
        let p = progress(for: player)
        return p.current >= p.target
    }
}

public struct SanctuaryAnimal: Equatable, Hashable, Codable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let species: String
    public let latinName: String
    public let world: WorldTheme
    public let assetName: String
    public let voiceIndex: Int
    public let habitatTag: String
    public let activeTime: String
    public let sizeLabel: String
    public let dietLabel: String
    public let unlockGoal: UnlockGoal
    public let trait: CompanionTrait
    public let quip: String
    public let facts: [AnimalFactNote]

    public init(
        id: String,
        name: String,
        species: String,
        latinName: String,
        world: WorldTheme,
        assetName: String,
        voiceIndex: Int,
        habitatTag: String,
        activeTime: String,
        sizeLabel: String,
        dietLabel: String,
        unlockGoal: UnlockGoal,
        trait: CompanionTrait,
        quip: String,
        facts: [AnimalFactNote]
    ) {
        self.id = id
        self.name = name
        self.species = species
        self.latinName = latinName
        self.world = world
        self.assetName = assetName
        self.voiceIndex = voiceIndex
        self.habitatTag = habitatTag
        self.activeTime = activeTime
        self.sizeLabel = sizeLabel
        self.dietLabel = dietLabel
        self.unlockGoal = unlockGoal
        self.trait = trait
        self.quip = quip
        self.facts = facts
    }
}

/// 18 collectible Sanctuary animals (6 per world) with 54 uplifting, funny, scientifically grounded
/// naturalist facts exploring quirky behavior, super senses, courtship, family roles, and human ties.
public enum SanctuaryCatalog {
    public static let starterIds: Set<String> = ["rusty", "mochi", "pip"]

    public static let animals: [SanctuaryAnimal] = [
        // =========================================================================
        // WORLD 1: RED PANDA GROVE (6 Animals)
        // =========================================================================
        SanctuaryAnimal(
            id: "rusty",
            name: "Rusty",
            species: "Red Panda",
            latinName: "Ailurus fulgens",
            world: .redPandaGrove,
            assetName: "companion-rusty",
            voiceIndex: 0,
            habitatTag: "Himalayan Bamboo Mist",
            activeTime: "Dawn & Dusk",
            sizeLabel: "58 cm (+45 cm tail)",
            dietLabel: "Bamboo & Berries",
            unlockGoal: .starter,
            trait: .extraCeilingShot,
            quip: "Standing tall with both paws up for your next bank shot!",
            facts: [
                AnimalFactNote(
                    id: "rusty-1",
                    title: "Sweet-Tooth Cousins",
                    category: .humanEvolution,
                    body: "Red pandas are the only known non-primate mammals whose taste receptors can taste artificial sweeteners like sucralose and aspartame—a quirky sweet-tooth trait they evolved independently alongside humans!"
                ),
                AnimalFactNote(
                    id: "rusty-2",
                    title: "The Dramatic 'Big Stand'",
                    category: .behavior,
                    body: "When startled or excited, a red panda rears straight up on its hind legs and waves both front paws overhead to look imposing—an evolutionary bluff that almost always makes onlookers grin instead."
                ),
                AnimalFactNote(
                    id: "rusty-3",
                    title: "Convergent False Thumbs",
                    category: .anatomy,
                    body: "Red pandas evolved an enlarged wrist bone called a radial sesamoid that works like an opposable thumb for gripping thin bamboo—the exact same anatomical trick giant pandas evolved separately millions of years apart."
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "pema",
            name: "Pema",
            species: "Himalayan Monal",
            latinName: "Lophophorus impejanus",
            world: .redPandaGrove,
            assetName: "companion-pema",
            voiceIndex: 1,
            habitatTag: "Rhododendron Slopes",
            activeTime: "Daytime",
            sizeLabel: "70 cm",
            dietLabel: "Roots & Wild Berries",
            unlockGoal: .worldStars(world: .redPandaGrove, target: 15),
            trait: .bankShotMastery,
            quip: "Flashing nine iridescent feather colors for every crisp ricochet!",
            facts: [
                AnimalFactNote(
                    id: "pema-1",
                    title: "Nine-Color Disco Courtship",
                    category: .courtship,
                    body: "Male Himalayan monals gleam in metallic copper, emerald, and sapphire thanks to microscopic feather prisms, and during courtship they fan their cinnamon tails, bob their curled wire-like crown crests, and hop in slow theatrical circles."
                ),
                AnimalFactNote(
                    id: "pema-2",
                    title: "The Built-In Snow Shovel",
                    category: .behavior,
                    body: "Rather than migrating far when winter snow blankets alpine slopes, monals use their curved stout beaks like tiny garden trowels to dig cozy foraging trenches straight through the snowpack."
                ),
                AnimalFactNote(
                    id: "pema-3",
                    title: "Morning Flute Roll Call",
                    category: .perception,
                    body: "Monals greet sunrise with soaring, flute-like whistles that carry clearly across foggy mountain ridges, letting scattered flock neighbors check in across steep valleys."
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "tenzin",
            name: "Tenzin",
            species: "Snow Leopard",
            latinName: "Panthera uncia",
            world: .redPandaGrove,
            assetName: "companion-tenzin",
            voiceIndex: 2,
            habitatTag: "High Alpine Ridges",
            activeTime: "Dawn & Dusk",
            sizeLabel: "110 cm (+90 cm tail)",
            dietLabel: "Highland Forager",
            unlockGoal: .stagesCleared(target: 5),
            trait: .avalancheBonus,
            quip: "Carrying my fluffy tail in my mouth while cheering your avalanches!",
            facts: [
                AnimalFactNote(
                    id: "tenzin-1",
                    title: "The Fluffy Tail Pacifier",
                    category: .behavior,
                    body: "Snow leopards have plush tails nearly as long as their entire bodies and are famously photographed gently holding the fluffy tip in their own mouths like a cozy security blanket while lounging."
                ),
                AnimalFactNote(
                    id: "tenzin-2",
                    title: "Chuffs Instead of Roars",
                    category: .anatomy,
                    body: "Unlike lions and tigers, snow leopards cannot roar—their vocal folds lack the thick fibro-elastic pads needed for deep reverberation, so they greet friendly faces with a warm, breathy snort called a 'chuff'!"
                ),
                AnimalFactNote(
                    id: "tenzin-3",
                    title: "Natural Mountain Snowshoes",
                    category: .anatomy,
                    body: "Their oversized, fur-cushioned paws spread weight like built-in snowshoes, while extra-wide nasal passages warm crisp mountain air before it ever reaches their lungs."
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "nima",
            name: "Nima",
            species: "Himalayan Marmot",
            latinName: "Marmota himalayana",
            world: .redPandaGrove,
            assetName: "companion-nima",
            voiceIndex: 3,
            habitatTag: "Sunny Alpine Meadows",
            activeTime: "Daytime",
            sizeLabel: "55 cm",
            dietLabel: "Clover & Blossoms",
            unlockGoal: .totalPops(target: 120),
            trait: .doublePeek,
            quip: "Standing on lookout duty to spot two bubbles ahead!",
            facts: [
                AnimalFactNote(
                    id: "nima-1",
                    title: "Polite Nose-Touch Greetings",
                    category: .behavior,
                    body: "Himalayan marmots live in cheerful multi-family neighborhoods and greet burrow-mates every morning by touching noses and pressing cheeks together before strolling out to sunbathe."
                ),
                AnimalFactNote(
                    id: "nima-2",
                    title: "Squeaky Meadow Broadcasts",
                    category: .perception,
                    body: "Marmot whistles aren't random squeaks—they tune the pitch and cadence of their calls to tell the neighborhood whether they spotted a soaring bird overhead or a curious hiker on the trail."
                ),
                AnimalFactNote(
                    id: "nima-3",
                    title: "Champion Winter Slumber Parties",
                    category: .genderRoles,
                    body: "Whole marmot families curl up together inside grass-lined underground chambers for a six-month winter sleepover, taking turns warming the edges so every youngster stays toasty until spring blooms."
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "bramble",
            name: "Bramble",
            species: "Royle's Pika",
            latinName: "Ochotona roylei",
            world: .redPandaGrove,
            assetName: "companion-bramble",
            voiceIndex: 4,
            habitatTag: "Mossy Talus Boulders",
            activeTime: "Daytime",
            sizeLabel: "18 cm",
            dietLabel: "Wildflowers & Herbs",
            unlockGoal: .totalBankShots(target: 5),
            trait: .fasterFireball,
            quip: "Eep! Gathering colorful bouquets and charging Beams fast!",
            facts: [
                AnimalFactNote(
                    id: "bramble-1",
                    title: "Herbal Bouquet Architects",
                    category: .behavior,
                    body: "Every summer, pikas dash across meadows gathering wildflowers into tidy sun-dried 'haypiles'—and they deliberately mix in mildly aromatic alpine herbs whose natural plant compounds keep the stash fresh all winter!"
                ),
                AnimalFactNote(
                    id: "bramble-2",
                    title: "Tiny Rabbit Cousins",
                    category: .humanEvolution,
                    body: "Even though pikas look like round little hamsters with teddy-bear ears, they are actually close evolutionary cousins of rabbits and hares—and unlike hamsters, they sport zero visible tail."
                ),
                AnimalFactNote(
                    id: "bramble-3",
                    title: "Personal Signature 'Eep!'",
                    category: .perception,
                    body: "Pikas announce their sunny boulder perches with a crisp squeaky-toy 'eep!' that bounces off canyon walls, and each individual pika carries a recognizable vocal pitch neighbors learn by ear."
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "kora",
            name: "Kora",
            species: "Golden Snub-Nosed Monkey",
            latinName: "Rhinopithecus roxellana",
            world: .redPandaGrove,
            assetName: "companion-kora",
            voiceIndex: 5,
            habitatTag: "Frosty Fir Treetops",
            activeTime: "Daytime",
            sizeLabel: "68 cm",
            dietLabel: "Lichens, Buds & Fruit",
            unlockGoal: .maxSingleDrop(target: 8),
            trait: .wideCenterBucket,
            quip: "Dropping big clusters straight into the golden basket!",
            facts: [
                AnimalFactNote(
                    id: "kora-1",
                    title: "Primate Group Cuddle Piles",
                    category: .humanEvolution,
                    body: "Distant primate cousins of humans, golden snub-nosed monkeys beat mountain chill by forming giant multi-monkey hugging piles in high tree forks—tucking babies safely in the warm tangerine-furred center."
                ),
                AnimalFactNote(
                    id: "kora-2",
                    title: "The Allomothering Village",
                    category: .genderRoles,
                    body: "Troop moms happily share babysitting duties ('allomothering'), handing curious infants to trusted aunties and neighbors so every parent gets uninterrupted foraging breaks."
                ),
                AnimalFactNote(
                    id: "kora-3",
                    title: "Blue Faces & Courtship Style",
                    category: .courtship,
                    body: "Adults pair luminous sky-blue faces with fiery gold coats and cute upturned noses, and during courtship season males develop plump rosy lip corners to stand out in the snowy canopy."
                ),
            ]
        ),

        // =========================================================================
        // WORLD 2: SUNLIT CAT LOFT (6 Animals)
        // =========================================================================
        SanctuaryAnimal(
            id: "mochi",
            name: "Mochi",
            species: "Ginger Tabby",
            latinName: "Felis catus",
            world: .sunlitCatLoft,
            assetName: "companion-mochi",
            voiceIndex: 6,
            habitatTag: "Sunlit Conservatory Sill",
            activeTime: "Dawn & Dusk",
            sizeLabel: "46 cm",
            dietLabel: "Crunchy Treats",
            unlockGoal: .starter,
            trait: .doublePeek,
            quip: "Slow-blinking at you from the sunbeam—next two bubbles spotted!",
            facts: [
                AnimalFactNote(
                    id: "mochi-1",
                    title: "The Clever 'Solicitation Purr'",
                    category: .humanEvolution,
                    body: "Cats evolved a special breakfast-time purr that tucks a subtle high-pitched tone right inside the 300–600 Hz band of a human baby's cry—making it almost impossible for human brains to ignore!"
                ),
                AnimalFactNote(
                    id: "mochi-2",
                    title: "The X-Chromosome Orange Twist",
                    category: .genderRoles,
                    body: "Because the orange coat gene rides on the X chromosome, roughly 80% of ginger tabbies are male—females need two orange copies to be all-ginger, otherwise they turn out calico or tortoiseshell!"
                ),
                AnimalFactNote(
                    id: "mochi-3",
                    title: "Wrist Whisker Radar",
                    category: .perception,
                    body: "Beyond their famous cheek whiskers, cats also grow tiny carpal whiskers on the backs of their front wrists that feel subtle airflows and objects tucked right under their chin."
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "domino",
            name: "Domino",
            species: "Tuxedo Cat",
            latinName: "Felis catus",
            world: .sunlitCatLoft,
            assetName: "companion-domino",
            voiceIndex: 7,
            habitatTag: "Sunroom Bookshelf",
            activeTime: "Evening Zoomies",
            sizeLabel: "48 cm",
            dietLabel: "Salmon Biscuits",
            unlockGoal: .maxBankShotsInRun(target: 3),
            trait: .bankShotMastery,
            quip: "Dressed in black tie for your slickest wall ricochets!",
            facts: [
                AnimalFactNote(
                    id: "domino-1",
                    title: "The Slow-Blink Friendship Code",
                    category: .humanEvolution,
                    body: "University of Sussex experiments proved that narrowing your eyes and slowly blinking at a cat is real feline sign language for trust—even unfamiliar cats are far more likely to trot right over afterward!"
                ),
                AnimalFactNote(
                    id: "domino-2",
                    title: "How Nature Paints White Mittens",
                    category: .anatomy,
                    body: "A tuxedo cat's crisp white socks and bib happen because pigment cells migrate from the spine down toward the belly before birth—when the wave pauses slightly early, nature leaves formal white gloves behind."
                ),
                AnimalFactNote(
                    id: "domino-3",
                    title: "Left-Pawed vs. Right-Pawed",
                    category: .genderRoles,
                    body: "Paw-preference studies found a fun feline split: female cats tend to reach for treats with their right paw first, while male cats more often lead with their left!"
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "clover",
            name: "Clover",
            species: "Calico Cat",
            latinName: "Felis catus",
            world: .sunlitCatLoft,
            assetName: "companion-clover",
            voiceIndex: 8,
            habitatTag: "Hanging Fern Hammock",
            activeTime: "Afternoon Sunbeams",
            sizeLabel: "45 cm",
            dietLabel: "Catnip & Cream",
            unlockGoal: .maxComboEver(target: 4),
            trait: .extraCeilingShot,
            quip: "Stretching across the rafters to buy you an extra cozy shot!",
            facts: [
                AnimalFactNote(
                    id: "clover-1",
                    title: "Living Genetic Patchworks",
                    category: .genderRoles,
                    body: "Roughly 99.9% of calico cats are female because painting both orange and charcoal patches takes two X chromosomes—every tiny skin patch randomly flips one X off, making each coat completely unrepeatable."
                ),
                AnimalFactNote(
                    id: "clover-2",
                    title: "Catnip's Secret Bug-Spray Perk",
                    category: .perception,
                    body: "Catnip's nepetalactone triggers blissful feline scent receptors—and scientists recently discovered that rolling in bruised catnip leaves also coats a cat's fur with a natural mosquito repellent!"
                ),
                AnimalFactNote(
                    id: "clover-3",
                    title: "The Question-Mark Tail Greeting",
                    category: .behavior,
                    body: "When a cat trots over with its tail held straight upright and hooked at the tip like a soft question mark, it's flashing one of feline body language's happiest 'glad to see you!' hellos."
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "biscuit",
            name: "Biscuit",
            species: "Maine Coon",
            latinName: "Felis catus",
            world: .sunlitCatLoft,
            assetName: "companion-biscuit",
            voiceIndex: 9,
            habitatTag: "Cedar Window Seat",
            activeTime: "Dawn Patrol",
            sizeLabel: "95 cm (with tail)",
            dietLabel: "Hearty Kibble",
            unlockGoal: .totalIceCracked(target: 8),
            trait: .avalancheBonus,
            quip: "Trilling like a giant songbird for every big bubble drop!",
            facts: [
                AnimalFactNote(
                    id: "biscuit-1",
                    title: "Musical Trills Over Meows",
                    category: .behavior,
                    body: "Maine Coons often skip ordinary meows in favor of rolling, bird-like chirps and trills—sounds mother cats originally use to call kittens that this gentle giant happily keeps for life."
                ),
                AnimalFactNote(
                    id: "biscuit-2",
                    title: "Polydactyl 'Mitten Paws'",
                    category: .anatomy,
                    body: "Many Maine Coons naturally inherit extra toes—nicknamed mitten paws—which spread out like cozy built-in snowshoes and once earned them legendary fame as steady-footed ship mascots."
                ),
                AnimalFactNote(
                    id: "biscuit-3",
                    title: "Surprising Water Fans",
                    category: .behavior,
                    body: "Thanks to a dense, water-repellent shaggy coat, Maine Coons often delight in batting at trickling faucets, dipping paws into water bowls, and watching raindrops race down sunroom windows."
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "soot",
            name: "Soot",
            species: "Bombay Black Cat",
            latinName: "Felis catus",
            world: .sunlitCatLoft,
            assetName: "companion-soot",
            voiceIndex: 10,
            habitatTag: "Twilight Lantern Alcove",
            activeTime: "Starlight",
            sizeLabel: "46 cm",
            dietLabel: "Midnight Snacks",
            unlockGoal: .endlessHighScore(target: 2000),
            trait: .fasterFireball,
            quip: "Copper eyes gleaming—Column Beam charges in a 5-pop streak!",
            facts: [
                AnimalFactNote(
                    id: "soot-1",
                    title: "Built-In Starlight Mirrors",
                    category: .perception,
                    body: "Behind a cat's retina sits a reflective mirror layer called the tapetum lucidum that bounces incoming moonlight through the eye a second time—giving cats roughly six times better dim-light vision than humans!"
                ),
                AnimalFactNote(
                    id: "soot-2",
                    title: "Velcro Air-Conditioner Tongues",
                    category: .anatomy,
                    body: "A cat's tongue is studded with tiny hollow backward-facing spines that wick saliva straight to the skin—acting as both a tangle-busting comb and an evaporative summer cooling system!"
                ),
                AnimalFactNote(
                    id: "soot-3",
                    title: "Celebrated Good-Luck Charms",
                    category: .humanEvolution,
                    body: "Across Japan, Scotland, and maritime tradition, sleek black cats have long been cherished as joyful bringers of prosperous homes, warm hearths, and lucky voyages."
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "misty",
            name: "Misty",
            species: "Sand Cat",
            latinName: "Felis margarita",
            world: .sunlitCatLoft,
            assetName: "companion-misty",
            voiceIndex: 11,
            habitatTag: "Warm Terracotta Loft",
            activeTime: "Twilight",
            sizeLabel: "48 cm",
            dietLabel: "Warm Conservatory Snacks",
            unlockGoal: .worldStars(world: .sunlitCatLoft, target: 15),
            trait: .wideCenterBucket,
            quip: "Barking like a tiny puppy whenever you hit the 250 basket!",
            facts: [
                AnimalFactNote(
                    id: "misty-1",
                    title: "The Forever-Kitten Face",
                    category: .anatomy,
                    body: "Even fully grown adult sand cats keep wide-set ears, round plush cheeks, and huge curious eyes that make them look perpetually like adventurous kittens."
                ),
                AnimalFactNote(
                    id: "misty-2",
                    title: "A Cat That Barks Like a Puppy",
                    category: .courtship,
                    body: "During courtship season, sand cats astonish listeners by letting out a bright, rhythmic bark—sounding remarkably like a miniature puppy calling hello across moonlit dunes!"
                ),
                AnimalFactNote(
                    id: "misty-3",
                    title: "Zero-Footprint Fur Slippers",
                    category: .anatomy,
                    body: "Dense mats of soft fur grow right across the soles of a sand cat's paws, cushioning them from warm ground while leaving almost invisible footprints behind."
                ),
            ]
        ),

        // =========================================================================
        // WORLD 3: SONGBIRD CANOPY (6 Animals)
        // =========================================================================
        SanctuaryAnimal(
            id: "pip",
            name: "Pip",
            species: "Eastern Bluebird",
            latinName: "Sialia sialis",
            world: .songbirdCanopy,
            assetName: "companion-pip",
            voiceIndex: 12,
            habitatTag: "Cherry Blossom Bough",
            activeTime: "Dawn Chorus",
            sizeLabel: "18 cm",
            dietLabel: "Berries & Meadow Snacks",
            unlockGoal: .starter,
            trait: .fasterFireball,
            quip: "Singing a two-note harmony to charge your Beam in a 5-pop streak!",
            facts: [
                AnimalFactNote(
                    id: "pip-1",
                    title: "Blue Without Any Blue Pigment",
                    category: .perception,
                    body: "Bluebird feathers contain zero blue dye! Microscopic air pockets inside each feather scatter short blue wavelengths of sunlight—making their sky-blue coat pure optical physics."
                ),
                AnimalFactNote(
                    id: "pip-2",
                    title: "Dad's 'House Tour' Courtship",
                    category: .courtship,
                    body: "Male bluebirds scout cozy tree hollows, perch outside waving a decorative twig in their beak, and flutter one wing while singing to give prospective partners a real-estate tour!"
                ),
                AnimalFactNote(
                    id: "pip-3",
                    title: "Big Siblings Help Out",
                    category: .genderRoles,
                    body: "Young bluebirds from an early spring brood often stay nearby to help Mom and Dad feed and look after the summer's second nest of baby siblings."
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "ember",
            name: "Ember",
            species: "Ruby-throated Hummingbird",
            latinName: "Archilochus colubris",
            world: .songbirdCanopy,
            assetName: "companion-ember",
            voiceIndex: 13,
            habitatTag: "Sunlit Nectar Blossoms",
            activeTime: "Daytime",
            sizeLabel: "9 cm",
            dietLabel: "Flower Nectar",
            unlockGoal: .threeStarStages(target: 3),
            trait: .bankShotMastery,
            quip: "Zipping backwards through figure-eight arcs on your bank shots!",
            facts: [
                AnimalFactNote(
                    id: "ember-1",
                    title: "Backward & Upside-Down Flight",
                    category: .anatomy,
                    body: "Thanks to ball-and-socket shoulder joints that swivel 180 degrees, hummingbirds trace horizontal figure-eights up to 80 times a second—making them the only birds capable of sustained backward flight!"
                ),
                AnimalFactNote(
                    id: "ember-2",
                    title: "Colors Humans Can't Imagine",
                    category: .perception,
                    body: "With four color cone types compared to humans' three, hummingbirds see non-spectral hues like 'UV+green' and 'UV+red'—turning garden blossoms into glowing neon signposts."
                ),
                AnimalFactNote(
                    id: "ember-3",
                    title: "Cozy Micro-Hibernation Naps",
                    category: .behavior,
                    body: "On chilly nights, hummingbirds enter a peaceful power-saving sleep called torpor—slowing their heart rate from 1,200 beats a minute down to about 50 until morning sunbeams wake them up!"
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "hoot",
            name: "Hoot",
            species: "Northern Saw-whet Owl",
            latinName: "Aegolius acadicus",
            world: .songbirdCanopy,
            assetName: "companion-hoot",
            voiceIndex: 14,
            habitatTag: "Lantern Pine Hollow",
            activeTime: "Nocturnal",
            sizeLabel: "20 cm",
            dietLabel: "Midnight Woodland Snacks",
            unlockGoal: .totalLightningRows(target: 3),
            trait: .avalancheBonus,
            quip: "Toot-toot! Silent swoops and neon-pink underwings for big drops!",
            facts: [
                AnimalFactNote(
                    id: "hoot-1",
                    title: "3D Stereo Asymmetrical Ears",
                    category: .perception,
                    body: "Saw-whet owls have one ear opening positioned slightly higher on their skull than the other, letting their brain compare microsecond sound delays to pinpoint any rustle in 3D darkness!"
                ),
                AnimalFactNote(
                    id: "hoot-2",
                    title: "Glow-in-the-Dark Pink Underwings",
                    category: .perception,
                    body: "Shine an ultraviolet light beneath a saw-whet owl's wing and the feathers fluoresce bright magenta-pink from natural porphyrin pigments—a handy secret ornithologists use to tell ages apart!"
                ),
                AnimalFactNote(
                    id: "hoot-3",
                    title: "Tiny Owl, Giant Toot-Toot Song",
                    category: .courtship,
                    body: "No taller than a soda can, male saw-whet owls serenade mates with a cheerful, metronomic 'toot-toot-toot' up to 120 times per minute—sounding hilariously like a tiny truck backing up in the pines."
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "onyx",
            name: "Onyx",
            species: "American Crow",
            latinName: "Corvus brachyrhynchos",
            world: .songbirdCanopy,
            assetName: "companion-onyx",
            voiceIndex: 15,
            habitatTag: "Canopy Watchtower",
            activeTime: "Daytime",
            sizeLabel: "45 cm",
            dietLabel: "Nuts, Berries & Shiny Gifts",
            unlockGoal: .centerBucketHits(target: 8),
            trait: .wideCenterBucket,
            quip: "Bringing shiny smooth pebbles every time you nail the 250 basket!",
            facts: [
                AnimalFactNote(
                    id: "onyx-1",
                    title: "Human-Face Memory & Thank-You Gifts",
                    category: .humanEvolution,
                    body: "Crows recognize individual human faces for years, tell their friends who is kind, and are famous for leaving shiny thank-you trinkets—smooth pebbles, colorful buttons, or bottle caps—on favorite porches!"
                ),
                AnimalFactNote(
                    id: "onyx-2",
                    title: "Convergent Primate-Level Brains",
                    category: .humanEvolution,
                    body: "Even though birds and mammals split over 300 million years ago, crows evolved densely packed neuron clusters on an entirely different brain plan that rivals great apes at multi-step puzzles."
                ),
                AnimalFactNote(
                    id: "onyx-3",
                    title: "Snowboarding for Pure Fun",
                    category: .behavior,
                    body: "Crows have been filmed repeatedly sledding down snow-covered roofs on plastic jar lids—carrying the lid back up to the peak in their beak just for the joy of another ride!"
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "willow",
            name: "Willow",
            species: "Black-capped Chickadee",
            latinName: "Poecile atricapillus",
            world: .songbirdCanopy,
            assetName: "companion-willow",
            voiceIndex: 16,
            habitatTag: "Birch & Blossom Canopy",
            activeTime: "Daytime",
            sizeLabel: "13 cm",
            dietLabel: "Sunflower Seeds & Berries",
            unlockGoal: .totalFireballsUsed(target: 3),
            trait: .doublePeek,
            quip: "Puffed into a cozy borb and remembering the next two bubbles!",
            facts: [
                AnimalFactNote(
                    id: "willow-1",
                    title: "Growing Extra Memory Every Autumn",
                    category: .perception,
                    body: "Chickadees tuck thousands of seeds into separate bark crevices each fall—and their hippocampus literally grows up to 30% more memory neurons before winter so they remember nearly every hiding spot!"
                ),
                AnimalFactNote(
                    id: "willow-2",
                    title: "The Coded 'Dee-Dee-Dee' Bulletin",
                    category: .behavior,
                    body: "Their cheerful 'chick-a-dee-dee-dee' call is an exact flock language: counting how many extra 'dees' are tacked onto the end tells neighbors just how exciting a discovery is."
                ),
                AnimalFactNote(
                    id: "willow-3",
                    title: "Cozy Winter 'Borb' Mode",
                    category: .anatomy,
                    body: "On crisp mornings, chickadees fluff out their plumage into round feather spheres ('borbs'), trapping warm pockets of insulating air right next to their skin."
                ),
            ]
        ),
        SanctuaryAnimal(
            id: "zephyr",
            name: "Zephyr",
            species: "Common Swift",
            latinName: "Apus apus",
            world: .songbirdCanopy,
            assetName: "companion-zephyr",
            voiceIndex: 17,
            habitatTag: "High Cloud Thermals",
            activeTime: "Skyward",
            sizeLabel: "17 cm",
            dietLabel: "High-Breeze Snacks",
            unlockGoal: .dailyStreak(target: 2),
            trait: .extraCeilingShot,
            quip: "Gliding on warm thermals to hold the canopy up one extra shot!",
            facts: [
                AnimalFactNote(
                    id: "zephyr-1",
                    title: "Napping on the Wing for 10 Months",
                    category: .behavior,
                    body: "Common swifts can stay continuously airborne for up to 10 straight months without landing once—taking peaceful half-brain naps while spiraling gently on warm night updrafts!"
                ),
                AnimalFactNote(
                    id: "zephyr-2",
                    title: "Twilight Sky-Ascent Parties",
                    category: .perception,
                    body: "Every dusk and dawn, flocks of swifts climb over a mile into the sky together, using sunset polarized light and wind gradients to calibrate their internal compass."
                ),
                AnimalFactNote(
                    id: "zephyr-3",
                    title: "Equal-Partner Sky Parents",
                    category: .genderRoles,
                    body: "When swifts finally touch down to nest, both Mom and Dad share egg-warming and chick-feeding equally—often reuniting with the exact same partner at the exact same eaves year after year!"
                ),
            ]
        ),
    ]

    public static func animal(id: String) -> SanctuaryAnimal? {
        animals.first { $0.id == id }
    }

    public static func animals(in world: WorldTheme) -> [SanctuaryAnimal] {
        animals.filter { $0.world == world }
    }

    public static func starterAnimal(for world: WorldTheme) -> SanctuaryAnimal {
        switch world {
        case .redPandaGrove: return animal(id: "rusty") ?? animals[0]
        case .sunlitCatLoft: return animal(id: "mochi") ?? animals[6]
        case .songbirdCanopy: return animal(id: "pip") ?? animals[12]
        }
    }
}
