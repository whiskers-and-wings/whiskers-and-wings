import Foundation

public struct AnimalFact: Equatable, Hashable, Codable, Sendable, Identifiable {
    public var id: Int { stageId }
    public let stageId: Int
    public let world: WorldTheme
    public let title: String
    public let latinName: String
    public let body: String

    public init(stageId: Int, world: WorldTheme, title: String, latinName: String, body: String) {
        self.stageId = stageId
        self.world = world
        self.title = title
        self.latinName = latinName
        self.body = body
    }
}

/// 30 verified, accurate naturalist field-guide facts:
/// 10 Red Panda facts (Stages 1–10), 10 Cat facts (Stages 11–20), and 10 Bird facts (Stages 21–30).
public enum AnimalFactCatalog {
    public static let facts: [AnimalFact] = [
        // =========================================================================
        // WORLD 1: RED PANDA GROVE (Stages 1–10)
        // =========================================================================
        AnimalFact(
            stageId: 1, world: .redPandaGrove,
            title: "The Built-In Blanket",
            latinName: "Ailurus fulgens",
            body: "A red panda's bushy, ringed tail is nearly as long as its body. In freezing Himalayan winters, they curl it snugly around their face and nose like a warm fur scarf."
        ),
        AnimalFact(
            stageId: 2, world: .redPandaGrove,
            title: "The Clever False Thumb",
            latinName: "Ailurus fulgens",
            body: "Red pandas have an enlarged wrist bone called a radial sesamoid that acts like a 'false thumb,' letting them delicately grip and strip thin bamboo stems."
        ),
        AnimalFact(
            stageId: 3, world: .redPandaGrove,
            title: "The Original Panda",
            latinName: "Ailurus fulgens",
            body: "Red pandas were named 'panda' nearly 50 years before the giant panda! Despite sharing a love of bamboo, red pandas belong to their own unique family, Ailuridae."
        ),
        AnimalFact(
            stageId: 4, world: .redPandaGrove,
            title: "The Startled 'Big Stand'",
            latinName: "Ailurus fulgens",
            body: "When startled or excited, a red panda rears up on its hind legs and raises both front paws high to look bigger—a pose that mostly makes humans smile."
        ),
        AnimalFact(
            stageId: 5, world: .redPandaGrove,
            title: "Fire-Colored Cat",
            latinName: "Ailurus fulgens",
            body: "Their scientific name, Ailurus fulgens, translates to 'fire-colored cat' or 'shining cat'—a nod to their glowing russet coat catching the mountain sunlight."
        ),
        AnimalFact(
            stageId: 6, world: .redPandaGrove,
            title: "Head-First Tree Climbers",
            latinName: "Ailurus fulgens",
            body: "Flexible ankle joints let red pandas rotate their hind feet up to 180 degrees, so they can scamper straight down vertical tree trunks head-first."
        ),
        AnimalFact(
            stageId: 7, world: .redPandaGrove,
            title: "Twittering & Huff-Quacks",
            latinName: "Ailurus fulgens",
            body: "Instead of roaring, red pandas communicate with soft bird-like twitters, gentle squeaks, and an endearing puffing sound biologists call a 'huff-quack.'"
        ),
        AnimalFact(
            stageId: 8, world: .redPandaGrove,
            title: "Sweet-Tooth Bamboo Eaters",
            latinName: "Ailurus fulgens",
            body: "Unlike many carnivores, red pandas can taste sweetness—and they're the only known non-primate mammal able to taste the sweetness of sucralose and aspartame."
        ),
        AnimalFact(
            stageId: 9, world: .redPandaGrove,
            title: "Built-In Snow Boots",
            latinName: "Ailurus fulgens",
            body: "Thick tufts of fur grow directly on the soles of a red panda's paws, giving them warm insulation and steady traction on wet moss and icy mountain branches."
        ),
        AnimalFact(
            stageId: 10, world: .redPandaGrove,
            title: "Dawn & Dusk Explorers",
            latinName: "Ailurus fulgens",
            body: "Red pandas are crepuscular—most active during the quiet golden hours of dawn and twilight, spending much of the afternoon curled peacefully in high forks of trees."
        ),

        // =========================================================================
        // WORLD 2: SUNLIT CAT LOFT (Stages 11–20)
        // =========================================================================
        AnimalFact(
            stageId: 11, world: .sunlitCatLoft,
            title: "The Slow-Blink Kiss",
            latinName: "Felis catus",
            body: "Behavioral studies confirm that when a cat narrows its eyes and slowly blinks at you, it's a genuine signal of trust and affection—and blinking slowly back makes them approach."
        ),
        AnimalFact(
            stageId: 12, world: .sunlitCatLoft,
            title: "32 Muscles Per Ear",
            latinName: "Felis catus",
            body: "Each cat ear is controlled by 32 separate muscles, letting cats swivel each ear independently up to 180 degrees to pinpoint the faintest rustle across a room."
        ),
        AnimalFact(
            stageId: 13, world: .sunlitCatLoft,
            title: "The Healing Purr Frequency",
            latinName: "Felis catus",
            body: "A cat's purr vibrates between 25 and 150 Hertz—the exact acoustic frequency range shown in biomechanics research to soothe stress and stimulate bone and tissue repair."
        ),
        AnimalFact(
            stageId: 14, world: .sunlitCatLoft,
            title: "Whiskers as Measuring Tape",
            latinName: "Felis catus",
            body: "A cat's facial whiskers are rooted deep in nerve-rich follicles and roughly match the width of its body, acting as ultra-sensitive airflow and gap detectors in the dark."
        ),
        AnimalFact(
            stageId: 15, world: .sunlitCatLoft,
            title: "Unique Nose Prints",
            latinName: "Felis catus",
            body: "Just like human fingerprints, the tiny pattern of bumps and ridges on every cat's nose pad is completely one-of-a-kind."
        ),
        AnimalFact(
            stageId: 16, world: .sunlitCatLoft,
            title: "Meows Just for Humans",
            latinName: "Felis catus",
            body: "Adult cats rarely meow at one another—they developed their expressive repertoire of meows, trills, and chirps almost exclusively as a cozy language to talk to people."
        ),
        AnimalFact(
            stageId: 17, world: .sunlitCatLoft,
            title: "The Happy Question-Mark Tail",
            latinName: "Felis catus",
            body: "When a cat trots over with its tail held straight up and the tip curled into a soft question mark, it's offering one of feline body language's warmest greetings."
        ),
        AnimalFact(
            stageId: 18, world: .sunlitCatLoft,
            title: "Making Biscuits",
            latinName: "Felis catus",
            body: "Rhythmic paw kneading ('making biscuits') begins in kittenhood to comfort and nurse, and adult cats keep doing it whenever they feel deeply safe and content."
        ),
        AnimalFact(
            stageId: 19, world: .sunlitCatLoft,
            title: "Effortless Spring Leapers",
            latinName: "Felis catus",
            body: "A flexible spine and elastic leg tendons allow an ordinary house cat to leap smoothly up to six times its own body length in a single bound."
        ),
        AnimalFact(
            stageId: 20, world: .sunlitCatLoft,
            title: "They Know Their Names",
            latinName: "Felis catus",
            body: "Research from Sophia University proved that cats reliably recognize their own names—and even the names of other pets in the home—even when they choose to ignore you."
        ),

        // =========================================================================
        // WORLD 3: SONGBIRD CANOPY (Stages 21–30)
        // =========================================================================
        AnimalFact(
            stageId: 21, world: .songbirdCanopy,
            title: "Cozy Winter 'Borbs'",
            latinName: "Passeriformes",
            body: "When songbirds puff out their feathers into adorable round spheres ('borbs'), they trap warm pockets of insulating air next to their skin to stay toasty in chilly weather."
        ),
        AnimalFact(
            stageId: 22, world: .songbirdCanopy,
            title: "Backward-Flying Jewels",
            latinName: "Trochilidae",
            body: "Hummingbirds are the only birds capable of sustained backward flight and hovering upside-down briefly, beating their wings in a figure-eight pattern up to 80 times per second."
        ),
        AnimalFact(
            stageId: 23, world: .songbirdCanopy,
            title: "Crows Remember Faces",
            latinName: "Corvus brachyrhynchos",
            body: "Crows can recognize individual human faces for years, remember who treats them kindly, and even bring small shiny 'gifts' like buttons or smooth pebbles to favorite friends."
        ),
        AnimalFact(
            stageId: 24, world: .songbirdCanopy,
            title: "Stereo Owl Ears",
            latinName: "Strigiformes",
            body: "Many owls have asymmetrical ear openings—one slightly higher than the other—allowing them to triangulate both horizontal and vertical sound directions in total darkness."
        ),
        AnimalFact(
            stageId: 25, world: .songbirdCanopy,
            title: "Two-Part Harmony in One Throat",
            latinName: "Passeriformes",
            body: "Songbirds sing with a two-branched vocal organ called a syrinx, letting species like wood thrushes and cardinals harmonize two distinct notes simultaneously."
        ),
        AnimalFact(
            stageId: 26, world: .songbirdCanopy,
            title: "Pebble Proposals",
            latinName: "Pygoscelis papua",
            body: "Gentoo and Adélie penguins carefully search rocky beaches for the smoothest, prettiest pebble they can find to present to their chosen partner when building a nest together."
        ),
        AnimalFact(
            stageId: 27, world: .songbirdCanopy,
            title: "Ultraviolet Plumage",
            latinName: "Aves",
            body: "Most birds possess a fourth color receptor in their eyes that sees ultraviolet light, revealing shimmering hidden patterns on feathers and berries invisible to humans."
        ),
        AnimalFact(
            stageId: 28, world: .songbirdCanopy,
            title: "The Chickadee's Spatial Map",
            latinName: "Poecile atricapillus",
            body: "Black-capped chickadees hide thousands of seeds across a woodland each autumn and expand their brain's hippocampus every winter to remember nearly every hiding spot."
        ),
        AnimalFact(
            stageId: 29, world: .songbirdCanopy,
            title: "Sleeping on the Wing",
            latinName: "Apus apus",
            body: "Common swifts can stay airborne for up to 10 consecutive months without landing once, taking brief unihemispheric naps while gliding high on warm night air currents."
        ),
        AnimalFact(
            stageId: 30, world: .songbirdCanopy,
            title: "Regional Bird Dialects",
            latinName: "Zonotrichia leucophrys",
            body: "Just like humans, many songbirds learn local regional 'accents' from their parents and neighbors—white-crowned sparrows living just miles apart sing distinctly different tunes."
        ),
    ]

    public static func fact(forStageId stageId: Int) -> AnimalFact? {
        guard stageId >= 1 && stageId <= facts.count else { return nil }
        return facts[stageId - 1]
    }

    public static func facts(in world: WorldTheme) -> [AnimalFact] {
        facts.filter { $0.world == world }
    }

    public static func dailyFact(forDateKey dateKey: String) -> AnimalFact {
        let seed = DailyChallenge.seed(forDateKey: dateKey)
        let index = Int(seed % UInt64(facts.count))
        return facts[index]
    }
}
