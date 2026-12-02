import Foundation

// MARK: - QuoteCategory
// Scene buckets the on-device classifier maps photos into.

enum QuoteCategory: String, CaseIterable {
    case nature, animal, food, people, water, sky, plant, city, indoor
}

// MARK: - QuoteStyle
// The tone of the quote — independent of the photo content.
// `mixed` (default) uses the scene-aware classic quotes and sprinkles in the
// fun styles; the others draw purely from their own pool.

nonisolated enum QuoteStyle: String, CaseIterable, Identifiable {
    case mixed, classic, dad, anti, vong
    /// Christmas & New Year — only offered during the winter edition.
    case festive
    var id: String { rawValue }

    /// Styles offered right now (festive only in season).
    static func available(on date: Date = .now) -> [QuoteStyle] {
        allCases.filter { $0 != .festive || Season.isWinterEdition(date) }
    }

    /// A stored festive choice falls back to Mix once the season is over.
    func resolved(on date: Date = .now) -> QuoteStyle {
        self == .festive && !Season.isWinterEdition(date) ? .mixed : self
    }

    var emoji: String {
        switch self {
        case .mixed:   return "🎲"
        case .classic: return "📅"
        case .dad:     return "😅"
        case .anti:    return "🙃"
        case .vong:    return "😎"
        case .festive: return "🎄"
        }
    }

    func displayName(_ code: String) -> String {
        let de = code == "de"
        switch self {
        case .mixed:   return "Mix"
        case .classic: return de ? "Klassisch" : "Classic"
        case .dad:     return de ? "Flachwitz" : "Dad Joke"
        case .anti:    return de ? "Anti" : "Anti"
        case .vong:    return "Vong"
        case .festive: return de ? "Festtage" : "Holidays"
        }
    }
}

// MARK: - QuoteStore
// Positive calendar-style wisdom. Quotes are grouped into scene categories so
// the editor can pick something that fits the photo (with a general pool as
// fallback). Localized via the language code ("de" / "en").

nonisolated enum QuoteStore {

    // MARK: General pool (uplifting first, a few playful at the end)

    static let german: [String] = [
        "Jeder Tag ist ein Geschenk.",
        "Heute ist ein guter Tag, um glücklich zu sein.",
        "Das Beste kommt noch.",
        "Glaube an dich, dann tun es auch die anderen.",
        "Kleine Schritte führen zu grossen Zielen.",
        "Lächle – es steht dir gut.",
        "Du bist genau richtig, so wie du bist.",
        "Jeder Augenblick zählt.",
        "Träume gross und fang klein an.",
        "Das Glück findet, wer es teilt.",
        "Sei der Grund, warum jemand lächelt.",
        "Wer dankbar ist, hat immer genug.",
        "Mut steht am Anfang jeder schönen Geschichte.",
        "Hab Geduld mit dir – gut Ding will Weile haben.",
        "Heute ist der erste Tag vom Rest deines Lebens.",
        "Freude geteilt ist Freude verdoppelt.",
        "Die schönsten Dinge im Leben sind keine Dinge.",
        "Wer lacht, lebt länger.",
        "Sei du selbst, alle anderen gibt es schon.",
        "Vertraue dem Zauber des Anfangs.",
        "Gib niemals auf – der nächste Versuch gelingt.",
        "Es ist nie zu spät für einen Neuanfang.",
        "Glück ist kein Zufall, sondern eine Entscheidung.",
        "Jeder Tag hat seine eigene Schönheit.",
        "Das Leben ist bunt – trau dich, alle Farben zu nehmen.",
        "Auch der kleinste Funke kann ein Feuer entzünden.",
        "Sei freundlich, immer.",
        "Ein gutes Wort wirkt Wunder.",
        "Wer gibt, bekommt am meisten zurück.",
        "Mut wächst mit jedem Schritt.",
        "Aus Fehlern werden die besten Geschichten.",
        "Das Glück liegt im Augenblick.",
        "Vertraue darauf, dass alles seinen Weg findet.",
        "Jeder Mensch ist ein eigenes Wunder.",
        "Träume sind die Landkarten des Herzens.",
        "Lass dein Licht leuchten.",
        "Kleine Freuden machen das Leben gross.",
        "Nimm dir Zeit für die schönen Dinge.",
        "Wer staunt, bleibt jung.",
        "Ein Lächeln ist nie verschwendet.",
        "Sei stolz auf jeden Schritt.",
        "Vertraue deinem Tempo.",
        "Gutes beginnt mit dir.",
        "Hoffnung ist der beste Wegbegleiter.",
        "Halte fest, was dich zum Lachen bringt.",
        // Playful
        "Zoom rein – da sieht man mehr!",
        "Erinnerungen brauchen keine Megapixel.",
        "Lieber unscharf glücklich als scharf allein.",
        "Schönheit liegt im Auge des Zoomenden.",
        "Hauptsache, man erkennt noch, dass es schön war.",
        "Scharf ist nur der Senf.",
        "Wer wackelt, der lebt.",
        "Das perfekte Foto gibt es nicht. Dieses hier aber schon.",
        "Mit Herz statt Megapixeln.",
    ]

    static let english: [String] = [
        "Every day is a gift.",
        "Today is a good day to be happy.",
        "The best is yet to come.",
        "Believe in yourself and others will too.",
        "Small steps lead to big dreams.",
        "Smile – it suits you.",
        "You are enough, just as you are.",
        "Every moment counts.",
        "Dream big, start small.",
        "Happiness shared is happiness doubled.",
        "Be the reason someone smiles today.",
        "A grateful heart always has enough.",
        "Courage is where every good story begins.",
        "Be patient with yourself – good things take time.",
        "Today is the first day of the rest of your life.",
        "Joy shared is joy multiplied.",
        "The best things in life aren't things.",
        "Those who laugh, live longer.",
        "Be yourself – everyone else is taken.",
        "Trust the magic of new beginnings.",
        "Never give up – the next try will work.",
        "Collect moments, not things.",
        "Happiness is a choice, not a coincidence.",
        "Every day holds its own kind of beauty.",
        "Life is colorful – dare to use every shade.",
        "Even the smallest spark can start a fire.",
        "Be kind, always.",
        "A good word works wonders.",
        "Those who give get the most back.",
        "Courage grows with every step.",
        "The best stories come from mistakes.",
        "Happiness lives in the moment.",
        "Trust that everything finds its way.",
        "Every person is their own little wonder.",
        "Dreams are the maps of the heart.",
        "Let your light shine.",
        "Small joys make life big.",
        "Take time for the lovely things.",
        "Those who marvel stay young.",
        "A smile is never wasted.",
        "Be proud of every step.",
        "Trust your own pace.",
        "Good things start with you.",
        "Hope is the best companion.",
        "Hold on to whatever makes you laugh.",
        // Playful
        "Zoom in – you'll see more!",
        "Memories don't need megapixels.",
        "Better happily blurry than sharply alone.",
        "Beauty is in the eye of the zoomer.",
        "As long as you can tell it was nice.",
        "The only sharp thing here is the wit.",
        "If it wobbles, it lives.",
        "There's no perfect photo. Except this one.",
        "Made with heart, not megapixels.",
    ]

    // MARK: Category pools

    private static let categoryGerman: [QuoteCategory: [String]] = [
        .nature: ["Die Natur kennt keine schlechten Tage.",
                  "Geh raus – die Welt wartet auf dich.",
                  "In der Natur findet die Seele Ruhe.",
                  "Jeder Weg beginnt mit einem Schritt nach draussen.",
                  "Frische Luft ist das beste Vitamin.",
                  "Berge versetzt, wer einfach losgeht.",
                  "Draussen ist es am schönsten.",
                  "Die beste Aussicht kommt nach dem steilsten Weg.",
                  "Wer die Natur liebt, ist nie allein.",
                  "Glück wächst im Grünen.",
                  "Lauf öfter mal barfuss durchs Gras.",
                  "Die Erde lacht in Blumen und Bäumen.",
                  "Ein Spaziergang räumt den Kopf auf.",
                  "Die besten Ideen wachsen unter freiem Himmel.",
                  "Ein Tag im Grünen ist nie verloren.",
                  "Die Natur hat für alles eine Antwort.",
                  "Geh deinen Weg, Schritt für Schritt.",
                  "Wälder flüstern, wenn man leise wird.",
                  "Jede Jahreszeit hat ihren Zauber.",
                  "Wer wandert, findet mehr als den Weg.",
                  "Sonne tanken kostet nichts.",
                  "Die Welt ist ein grosser Abenteuerspielplatz."],
        .animal: ["Tiere lieben dich ohne Bedingungen.",
                  "Ein Tag mit Tieren ist nie verschwendet.",
                  "Die besten Freunde haben manchmal Fell.",
                  "Wer Tiere liebt, hat ein grosses Herz.",
                  "Tiere machen das Leben wärmer.",
                  "Ein Schwanzwedeln sagt mehr als tausend Worte.",
                  "Glück ist ein warmes Fellknäuel.",
                  "Tiere leben im Jetzt – lern von ihnen.",
                  "Jedes Tier ist ein kleines Wunder.",
                  "Pfötchen halten geht immer.",
                  "Ein treuer Blick sagt alles.",
                  "Tiere kennen keine schlechte Laune lang.",
                  "Wer schnurrt, hat es verstanden.",
                  "Vier Pfoten, ganz viel Herz.",
                  "Tierliebe macht die Welt sanfter.",
                  "Ein Tier an der Seite, nie allein.",
                  "Sie geben Liebe ohne zu rechnen.",
                  "Manche Engel haben Fell.",
                  "Ein Tag wird besser mit einem Tier."],
        .food: ["Das Auge isst mit.",
                "Gutes Essen ist gelebte Freude.",
                "Geteiltes Mahl schmeckt doppelt gut.",
                "Liebe geht durch den Magen.",
                "Ein voller Bauch lacht gern.",
                "Das Beste am Tag liegt oft auf dem Teller.",
                "Genuss braucht keine Eile.",
                "Selbstgemacht schmeckt am besten.",
                "Kaffee zuerst, dann der Rest.",
                "Wer gut isst, lebt gut.",
                "Ein gutes Essen versöhnt mit allem.",
                "Teilen macht jede Mahlzeit grösser.",
                "Ein gutes Frühstück ist der halbe Tag.",
                "Lieblingsessen ist auch ein Lieblingsmoment.",
                "Süsses Leben, süsser Moment.",
                "Hunger ist der beste Koch.",
                "Geniessen ist nie verschwendete Zeit.",
                "Ein Tisch voller Freunde ist ein Festmahl.",
                "Mit Liebe gekocht schmeckt am besten.",
                "Manchmal ist Kuchen die Antwort."],
        .people: ["Gemeinsam ist man weniger allein.",
                  "Die schönsten Momente teilt man.",
                  "Freundschaft ist das Salz des Lebens.",
                  "Zusammen lacht es sich am besten.",
                  "Menschen, die man liebt, sind das schönste Bild.",
                  "Ein Lächeln verbindet mehr als tausend Worte.",
                  "Gute Freunde sind das echte Vermögen.",
                  "Nähe ist das schönste Geschenk.",
                  "Zusammen ist man weniger erkältet – und glücklicher.",
                  "Erinnerungen macht man am liebsten zu zweit.",
                  "Wer teilt, hat doppelt so viel Freude.",
                  "Miteinander wird jeder Tag heller.",
                  "Echte Freundschaft kennt keine Entfernung.",
                  "Gemeinsam erinnert es sich am schönsten.",
                  "Liebe ist das schönste Geschenk.",
                  "Ein offenes Ohr ist Gold wert.",
                  "Wer zusammenhält, hält viel aus.",
                  "Die besten Geschichten schreibt man zusammen.",
                  "Nähe wärmt mehr als jede Sonne.",
                  "Zeit mit den Liebsten ist nie verschwendet."],
        .water: ["Lass die Sorgen einfach davonschwimmen.",
                 "Am Wasser wird die Seele leicht.",
                 "Das Meer macht das Herz weit.",
                 "Wo Wasser ist, ist Leben.",
                 "Das Rauschen der Wellen heilt alles.",
                 "Einfach mal die Füsse ins Wasser halten.",
                 "Das Meer fragt nicht, es trägt einfach.",
                 "Jede Welle ist ein Neuanfang.",
                 "Am Wasser zählt nur der Moment.",
                 "Blau macht den Kopf frei.",
                 "Am Ufer wird die Zeit ganz leicht.",
                 "Wasser erinnert uns ans Fliessen.",
                 "Ein Sprung ins Kühle weckt das Leben.",
                 "Wellen kommen und gehen, du bleibst.",
                 "Das Meer hat für jeden Platz.",
                 "Barfuss im Sand, frei im Kopf.",
                 "Stilles Wasser, klare Gedanken.",
                 "Lass dich treiben, nur ein bisschen.",
                 "Am Wasser atmet die Seele auf."],
        .sky: ["Halte dein Gesicht in die Sonne.",
               "Nach dem Regen kommt die Sonne.",
               "Der Himmel ist die Grenze – und auch die nicht.",
               "Jeder Sonnenuntergang ist ein neues Versprechen.",
               "Über den Wolken scheint immer die Sonne.",
               "Kopf hoch – der Himmel ist voller Möglichkeiten.",
               "Ein schöner Himmel kostet nichts.",
               "Sterne sieht nur, wer nach oben schaut.",
               "Jeder Morgen malt einen neuen Himmel.",
               "Träume sind so weit wie der Horizont.",
               "Schau hoch, da ist immer Platz für Träume.",
               "Wolken ziehen, der Himmel bleibt weit.",
               "Ein neuer Tag, ein neuer Himmel.",
               "Die Sonne geht für alle auf.",
               "Sterne erinnern uns, wie weit es geht.",
               "Über uns immer ein Stück Unendlichkeit.",
               "Morgenrot macht Mut.",
               "Der Himmel ist die schönste Leinwand.",
               "Atme tief, schau weit."],
        .plant: ["Wer Blumen sät, erntet Freude.",
                 "Wachse in deinem eigenen Tempo.",
                 "Auch kleine Pflanzen werden gross.",
                 "Blüh, wo du gepflanzt bist.",
                 "Geduld lässt jeden Garten blühen.",
                 "Jede Blüte war erst nur ein Samenkorn.",
                 "Wer pflanzt, glaubt an morgen.",
                 "Schönheit braucht Zeit zum Wachsen.",
                 "Ein Blumengruss macht jeden Tag heller.",
                 "Grünes Glück ist das schönste Glück.",
                 "Wer pflegt, sieht wachsen.",
                 "Aus kleinen Samen wird ein Wald.",
                 "Blühen braucht Zeit und Licht.",
                 "Grün tut der Seele gut.",
                 "Ein Garten ist gelebte Geduld.",
                 "Jedes Blatt erzählt vom Wachsen.",
                 "Wurzeln geben Halt, Blüten geben Freude.",
                 "Pflanzen lehren uns Geduld.",
                 "Lebe wie eine Blume: einfach blühen."],
        .city: ["Das Abenteuer beginnt vor der Haustür.",
                "Jede Strasse erzählt eine Geschichte.",
                "Die Stadt schläft nie – du musst es auch nicht.",
                "In jeder Ecke wartet etwas Neues.",
                "Grosse Träume brauchen grosse Städte.",
                "Lauf los und lass dich treiben.",
                "Lichter der Stadt, Wege voller Geschichten.",
                "Wer schaut, entdeckt überall Schönes.",
                "Auch im Trubel findet man stille Momente.",
                "Hinter jeder Tür eine neue Geschichte.",
                "Die Stadt gehört denen, die staunen.",
                "Verlauf dich ruhig, so findet man Neues.",
                "Lichter an, Sorgen aus.",
                "Jeder Weg hier führt zu etwas.",
                "Grosse Welt, kleine Wunder.",
                "Schritte machen die schönsten Wege.",
                "In der Menge findest du dein Tempo.",
                "Abenteuer wartet an der nächsten Ecke."],
        .indoor: ["Zuhause ist, wo dein Herz lacht.",
                  "Die gemütlichsten Momente sind die kleinsten.",
                  "Glück beginnt mit einem warmen Zuhause.",
                  "Ein gemütlicher Tag ist auch ein guter Tag.",
                  "Drinnen ist es am schönsten, wenn man sich mag.",
                  "Kleine Räume, grosse Gefühle.",
                  "Hauptsache warm, hauptsache daheim.",
                  "Das beste Sofa der Welt steht zuhause.",
                  "Gemütlichkeit ist auch eine Kunst.",
                  "Daheim ist das Herz am liebsten.",
                  "Ein warmer Tee macht jeden Tag weich.",
                  "Die besten Momente passen aufs Sofa.",
                  "Zuhause darf man ganz man selbst sein.",
                  "Gemütlich ist auch ein Gefühl.",
                  "Kleine Räume, grosse Geborgenheit.",
                  "Regen draussen, Glück drinnen.",
                  "Ein gutes Buch ist ein kleiner Urlaub.",
                  "Hier ist es schön, weil du hier bist."],
    ]

    private static let categoryEnglish: [QuoteCategory: [String]] = [
        .nature: ["Nature never has a bad day.",
                  "Go outside – the world is waiting.",
                  "In nature the soul finds rest.",
                  "Every journey starts with a step outdoors.",
                  "Fresh air is the best vitamin.",
                  "Mountains move for those who simply set off.",
                  "The outdoors is where you feel most alive.",
                  "The best view comes after the hardest climb.",
                  "Those who love nature are never alone.",
                  "Happiness grows in green places.",
                  "Walk barefoot through the grass more often.",
                  "The earth laughs in flowers and trees.",
                  "A walk clears the mind.",
                  "The best ideas grow under open skies.",
                  "A day in the green is never lost.",
                  "Nature has an answer for everything.",
                  "Walk your path, step by step.",
                  "Forests whisper to those who go quiet.",
                  "Every season has its own magic.",
                  "Those who wander find more than the way.",
                  "Soaking up the sun costs nothing.",
                  "The world is one big adventure playground."],
        .animal: ["Animals love you without conditions.",
                  "A day with animals is never wasted.",
                  "The best friends sometimes have fur.",
                  "Those who love animals have a big heart.",
                  "Animals make life warmer.",
                  "A wagging tail says more than a thousand words.",
                  "Happiness is a warm little ball of fur.",
                  "Animals live in the now – learn from them.",
                  "Every animal is a little miracle.",
                  "There's always time for a paw.",
                  "One loyal look says it all.",
                  "Animals never stay grumpy for long.",
                  "Those who purr have figured it out.",
                  "Four paws, a whole lot of heart.",
                  "Loving animals makes the world softer.",
                  "A companion with fur is never alone.",
                  "They give love without keeping score.",
                  "Some angels have fur.",
                  "Any day gets better with an animal."],
        .food: ["You eat with your eyes first.",
                "Good food is happiness you can taste.",
                "A shared meal tastes twice as good.",
                "The way to the heart is through the stomach.",
                "A full belly laughs easily.",
                "The best part of the day is often on the plate.",
                "Good things take their time to savor.",
                "Homemade tastes the best.",
                "Coffee first, then the rest.",
                "Eat well, live well.",
                "A good meal makes peace with everything.",
                "Sharing makes every meal bigger.",
                "A good breakfast is half the day.",
                "A favorite food is a favorite moment too.",
                "Sweet life, sweet moment.",
                "Hunger is the best chef.",
                "Savoring is never wasted time.",
                "A table full of friends is a feast.",
                "Cooked with love tastes the best.",
                "Sometimes cake is the answer."],
        .people: ["Together you're less alone.",
                  "The best moments are the ones we share.",
                  "Friendship is the salt of life.",
                  "Everything is better together.",
                  "The people you love are the loveliest picture.",
                  "A smile connects more than a thousand words.",
                  "Good friends are the real fortune.",
                  "Closeness is the loveliest gift.",
                  "Joy shared is joy doubled.",
                  "The best memories are made with others.",
                  "Laughter is best when it's shared.",
                  "Together every day gets brighter.",
                  "True friendship knows no distance.",
                  "The loveliest memories are shared.",
                  "Love is the loveliest gift.",
                  "A listening ear is worth gold.",
                  "Those who stick together can take a lot.",
                  "The best stories are written together.",
                  "Closeness warms more than any sun.",
                  "Time with loved ones is never wasted."],
        .water: ["Let your worries float away.",
                 "By the water the soul grows light.",
                 "The sea makes the heart wide.",
                 "Where there's water, there's life.",
                 "The sound of waves heals everything.",
                 "Just dip your feet in the water.",
                 "The sea doesn't ask, it simply carries you.",
                 "Every wave is a fresh start.",
                 "By the water, only the moment matters.",
                 "Blue clears the mind.",
                 "By the shore, time turns light.",
                 "Water reminds us to keep flowing.",
                 "A dip in the cool wakes up life.",
                 "Waves come and go, you remain.",
                 "The sea has room for everyone.",
                 "Barefoot in the sand, free in the mind.",
                 "Still water, clear thoughts.",
                 "Let yourself drift, just a little.",
                 "By the water the soul exhales."],
        .sky: ["Keep your face to the sunshine.",
               "After the rain comes the sun.",
               "The sky is the limit – and not even that.",
               "Every sunset is a new promise.",
               "Above the clouds the sun always shines.",
               "Chin up – the sky is full of possibilities.",
               "A beautiful sky costs nothing.",
               "Only those who look up see the stars.",
               "Every morning paints a brand-new sky.",
               "Dreams are as wide as the horizon.",
               "Look up, there's always room for dreams.",
               "Clouds pass, the sky stays wide.",
               "A new day, a new sky.",
               "The sun rises for everyone.",
               "Stars remind us how far it reaches.",
               "Above us, always a piece of infinity.",
               "A red dawn lifts the heart.",
               "The sky is the loveliest canvas.",
               "Breathe deep, look far."],
        .plant: ["Sow flowers, harvest joy.",
                 "Grow at your own pace.",
                 "Even little plants grow tall.",
                 "Bloom where you are planted.",
                 "Patience makes every garden bloom.",
                 "Every flower was once just a seed.",
                 "To plant is to believe in tomorrow.",
                 "Beauty takes time to grow.",
                 "A flower brightens any day.",
                 "Green happiness is the loveliest kind.",
                 "Those who tend, see things grow.",
                 "From tiny seeds grows a forest.",
                 "Blooming needs time and light.",
                 "Green is good for the soul.",
                 "A garden is patience in practice.",
                 "Every leaf tells of growing.",
                 "Roots give support, blossoms give joy.",
                 "Plants teach us patience.",
                 "Live like a flower: just bloom."],
        .city: ["Adventure begins at your front door.",
                "Every street tells a story.",
                "The city never sleeps – and neither must you.",
                "Around every corner waits something new.",
                "Big dreams need big cities.",
                "Set off and let yourself wander.",
                "City lights, streets full of stories.",
                "Those who look find beauty everywhere.",
                "Even in the bustle you can find quiet moments.",
                "Behind every door, a new story.",
                "The city belongs to those who marvel.",
                "Get lost a little, that's how you find new things.",
                "Lights on, worries off.",
                "Every path here leads to something.",
                "Big world, little wonders.",
                "Footsteps make the loveliest roads.",
                "In the crowd you'll find your pace.",
                "Adventure waits around the next corner."],
        .indoor: ["Home is where your heart laughs.",
                  "The coziest moments are the smallest ones.",
                  "Happiness starts with a warm home.",
                  "A cozy day is a good day too.",
                  "Indoors is best when you enjoy the company.",
                  "Small rooms, big feelings.",
                  "As long as it's warm and home.",
                  "The best couch in the world is at home.",
                  "Coziness is an art too.",
                  "Home is where the heart likes to be.",
                  "A warm tea softens any day.",
                  "The best moments fit on the couch.",
                  "At home you can be fully yourself.",
                  "Cozy is a feeling too.",
                  "Small rooms, big comfort.",
                  "Rain outside, happiness inside.",
                  "A good book is a little holiday.",
                  "It's lovely here because you're here."],
    ]

    // MARK: Style pools (tone-based, independent of the photo)

    // Dad jokes / groan-worthy one-liners.
    static let dadGerman: [String] = [
        "Ich bin nicht unscharf. Ich bin impressionistisch.",
        "Mein Fotostil nennt sich liebevoll: abstrakt.",
        "Schwarz-Weiss-Denken? Nein, ich nehm alle Filter.",
        "Nennt mich ruhig Pixel-Picasso.",
        "Warum scharf? Ich bin im Sparmodus.",
        "Mein Auto fokussiert. Ich nicht.",
        "Ich knipse nur in Bestform. Heute war Ruhetag.",
        "Dieses Bild ist ein Volltreffer. Leider daneben.",
        "Ich sehe das Glas halb voll – und total verwackelt.",
        "Qualität kommt von Qual. Steht da nicht zufällig.",
        "Ich hab den Moment eingefangen. Er ist entkommen.",
        "Ich bin nicht verwackelt, ich bin in Bewegung.",
        "Mein Stativ? Heisst zwei zittrige Hände.",
        "Fotografieren kann jeder. Treffen ist die Kunst.",
        "Ich mach Kunst. Sagt zumindest niemand.",
        "Der Autofokus und ich: eine komplizierte Beziehung.",
        "Ich knipse mit Gefühl. Schärfe war keins davon.",
        "Mein Daumen ist mein bester Bildpartner.",
        "Scharfstellen ist was für Anfänger.",
        "Ich hab Talent. Es versteckt sich nur gut.",
        "Mein Motiv war schneller als mein Finger.",
        "Unschärfe ist auch nur Geschmackssache.",
        "Bildqualität? Ich setze auf Persönlichkeit.",
    ]
    static let dadEnglish: [String] = [
        "I'm not blurry. I'm impressionist.",
        "My photography style is lovingly called: abstract.",
        "Black-and-white thinking? No, I'll take all the filters.",
        "Just call me Pixel Picasso.",
        "Why focus when you can vibe?",
        "My camera has commitment issues with focus.",
        "I only shoot at my best. Today was a rest day.",
        "This shot is a bullseye. Just on the wrong target.",
        "I see the glass half full – and totally shaky.",
        "I captured the moment. It got away.",
        "I told a photography joke. It didn't develop well.",
        "I'm not shaky, I'm full of energy.",
        "My tripod? Two trembling hands.",
        "Anyone can take photos. Hitting the subject is the art.",
        "I make art. At least nobody says so.",
        "Autofocus and I have a complicated relationship.",
        "I shoot with feeling. Sharpness wasn't one of them.",
        "My thumb is my best co-star.",
        "Focusing is for beginners.",
        "I have talent. It just hides well.",
        "My subject was faster than my finger.",
        "Blur is a matter of taste, really.",
        "I catch the light. It keeps escaping me.",
    ]

    // Anti-quotes: the ironic twist on calendar wisdom.
    static let antiGerman: [String] = [
        "Jeder Tag ist eine neue Chance, ihn auf morgen zu verschieben.",
        "Der frühe Vogel kann mich mal.",
        "Wer rastet, der ruht sich verdient aus.",
        "Erst wenn der Akku leer ist, merkst du: Fotos machen nicht satt.",
        "Gut Ding will Weile haben. Ich hab aber keine.",
        "Wer suchet, der nervt.",
        "Lächle, und die Leute fragen sich, was du vorhast.",
        "Harte Arbeit zahlt sich später aus. Faulheit sofort.",
        "Ich folgte meinen Träumen. Sie führten zurück zum Sofa.",
        "Aller Anfang ist schwer. Deshalb fang ich gar nicht erst an.",
        "Ordnung ist das halbe Leben. Die schönere Hälfte ist Chaos.",
        "Carpe Diem? Carpe Couch.",
        "Morgen ist auch noch ein Tag. Übermorgen sowieso.",
        "Ich bin nicht faul, ich spare Energie.",
        "Pläne sind nur Vorschläge.",
        "Multitasking: mehrere Dinge gleichzeitig aufschieben.",
        "Wer früh aufsteht, ist den ganzen Tag müde.",
        "Ich hab da eine To-do-Liste. Irgendwo.",
        "Der Weg ist das Ziel. Also bleib ich liegen.",
        "Übung macht den Meister. Klingt nach Arbeit.",
        "Erfolg ist, wenn der Akku den Tag übersteht.",
        "Selbst ist man. Aber bitte erst nach dem Kaffee.",
        "Das Leben ist kurz. Also keine Eile.",
    ]
    static let antiEnglish: [String] = [
        "Every day is a fresh chance to put it off till tomorrow.",
        "The early bird can wait.",
        "Those who rest have earned it.",
        "Only when the battery dies do you learn photos won't feed you.",
        "Good things take time. I don't have any.",
        "Smile, and people wonder what you're up to.",
        "Hard work pays off later. Laziness pays off now.",
        "I followed my dreams. They led back to the couch.",
        "Every beginning is hard. So I just don't start.",
        "Tidiness is half of life. The nicer half is chaos.",
        "Carpe Diem? Carpe Couch.",
        "Be yourself. Unless you can be asleep.",
        "Tomorrow is another day. So is the day after.",
        "I'm not lazy, I'm saving energy.",
        "Plans are just suggestions.",
        "Multitasking: postponing several things at once.",
        "Early risers are tired all day.",
        "I have a to-do list. Somewhere.",
        "The journey is the goal. So I'll stay put.",
        "Practice makes perfect. Sounds like work.",
        "Success is the battery making it through the day.",
        "Do it yourself. But after coffee, please.",
        "Life is short. So no rush.",
    ]

    // Vong / meme speak — boomer app meets internet meme language.
    static let vongGerman: [String] = [
        "I bims, 1 Foto vong Qualität her.",
        "Bild ist 1 Meisterwerk, lass mal Museum.",
        "Schärfe? Kenn i nich, bin reich an Herz.",
        "0 Pixel, 100 Vibes.",
        "Du knipst vong Niveau her.",
        "Das Foto macht mi 1 Freude im Bauch.",
        "So unscharf, so Kunst, much wow.",
        "Mein Style ist 1 Legende vong selbst her.",
        "Hier 1 Erinnerung, frisch vong Herzen.",
        "Knipse 1 Bild, ohne 1 bisschen Plan.",
        "Dieses Bild: maximal verwackelt, minimal egal.",
        "Lass mal Likes regnen vong Familie her.",
        "I bims, 1 Talent vong Herzen her.",
        "Bild macht 1 Freude, lass mal feiern.",
        "Schärfe ist mir 1 egal, Vibe ist mir 1 wichtig.",
        "Foto ist 1 Hammer, vong Gefühl her.",
        "Lass mal staunen, 1 Kunstwerk incoming.",
        "Pixel sind wenig, Herz ist viel.",
        "Bin 1 Fan vong diesem Moment her.",
        "Erinnerung gespeichert, 1 für immer.",
        "Dieses Bild slappt, frag nich nach Fokus.",
        "Wackelig, aber 1 Liebe.",
        "Heute 1 guter Tag vong Foto her.",
    ]
    static let vongEnglish: [String] = [
        "i can has masterpiece?",
        "0 pixels, 100 vibes.",
        "such blur, very art, much wow.",
        "no thoughts, just vibes.",
        "sharpness who? never met.",
        "max shaky, min worry, full vibe.",
        "this pic slaps, do not perceive the focus.",
        "my style is legend, mostly of itself.",
        "much memory, very heart, wow.",
        "let the likes rain, fam.",
        "so art, much blur, very gallery.",
        "main character energy, side character focus.",
        "such moment, very capture, wow.",
        "vibes immaculate, focus optional.",
        "10/10 memory, 0/10 sharpness.",
        "me, myself and the blur.",
        "art is subjective, so is focus.",
        "this photo? iconic. the focus? gone.",
        "much love, very pixel-light.",
        "caught the feeling, missed the focus.",
        "big art energy, small pixel count.",
        "the blur is part of the brand.",
        "soft photo, strong vibe.",
    ]

    // Christmas & New Year (winter edition only, see `Season`).
    static let festiveGerman: [String] = [
        "Frohe Weihnachten und einen guten Rutsch!",
        "Besinnliche Feiertage im Kreise der Liebsten.",
        "Alle Jahre wieder – und jedes Jahr verwackelter.",
        "Oh du fröhliche, oh du unscharfe.",
        "Stille Nacht, verwackelte Nacht.",
        "Leise rieselt der Schnee. Und das Bildrauschen.",
        "Der Baum ist schief. Das Foto auch. Passt.",
        "Weihnachten ist, wenn Opa das Handy richtig rum hält.",
        "Guetzli gebacken. Diät verschoben auf nächstes Jahr.",
        "Raclette ist kein Essen, sondern ein Lebensgefühl.",
        "Fondue chinoise: Wer sein Fleisch verliert, macht den Abwasch.",
        "Das schönste Geschenk ist Zeit. Und ein neues Handy.",
        "Vom Christkind gebracht, von Opa fotografiert.",
        "Oh Tannenbaum, du bist ganz unscharf.",
        "Ich hab das Christkind gesehen. Beweisfoto anbei.",
        "Ein gutes neues Jahr – möge der Autofokus mit dir sein.",
        "Guten Rutsch! Und bitte nicht auf dem Glatteis.",
        "Prosit Neujahr! Das Feuerwerk war schärfer als das Foto.",
        "Neues Jahr, neues Glück, gleiche Kamera-Einstellungen.",
        "Vorsatz fürs neue Jahr: Linse putzen. Vielleicht.",
        "Mein Vorsatz: weniger Vorsätze.",
        "Um Mitternacht gezoomt. Feuerwerk verpasst.",
        "Bleigiessen sagt: Es wird ein verwackeltes Jahr.",
        "Zum neuen Jahr nur das Beste – vor allem Schärfe.",
        "Gesundheit, Glück und Gigabytes fürs neue Jahr!",
    ]
    static let festiveEnglish: [String] = [
        "Merry Christmas and a Happy New Year!",
        "Peaceful holidays with your loved ones.",
        "Every year again – and every year shakier.",
        "Silent night, blurry night.",
        "Let it snow – and let it pixelate.",
        "The tree is crooked. So is the photo. Perfect.",
        "Christmas is when Grandpa holds the phone the right way up.",
        "Cookies baked. Diet postponed until next year.",
        "The best gift is time. And a new phone.",
        "O Christmas tree, how blurry are thy branches.",
        "I saw Santa. Photographic evidence attached.",
        "Happy New Year – may the autofocus be with you.",
        "Cheers to the new year! The fireworks were sharper than the photo.",
        "New year, new luck, same camera settings.",
        "New Year's resolution: clean the lens. Maybe.",
        "My resolution: fewer resolutions.",
        "Zoomed in at midnight. Missed the fireworks.",
        "Health, happiness and gigabytes for the new year!",
        "All the best for the new year – especially focus.",
        "Home for the holidays. Thumb on the lens.",
    ]

    static func stylePool(_ style: QuoteStyle, code: String) -> [String] {
        let de = code == "de"
        switch style {
        case .dad:  return de ? dadGerman : dadEnglish
        case .anti: return de ? antiGerman : antiEnglish
        case .vong: return de ? vongGerman : vongEnglish
        case .festive: return de ? festiveGerman : festiveEnglish
        default:    return []
        }
    }

    // MARK: Public API

    static func all(_ code: String) -> [String] {
        code == "de" ? german : english
    }

    static func random(_ code: String) -> String {
        all(code).randomElement() ?? (code == "de" ? "Jeder Tag ist ein Geschenk."
                                                    : "Every day is a gift.")
    }

    /// Scene-aware classic pool (categories + general fallback).
    private static func classicPool(matching categories: Set<QuoteCategory>,
                                    code: String) -> [String] {
        guard !categories.isEmpty else { return all(code) }
        let table = code == "de" ? categoryGerman : categoryEnglish
        var pool: [String] = []
        for cat in categories { pool += table[cat] ?? [] }
        pool += Array(all(code).shuffled().prefix(8))
        return pool
    }

    /// Main entry point. Picks a quote for the chosen style.
    /// - `.classic` → scene-aware classic quotes
    /// - `.dad`/`.anti`/`.vong` → that style only
    /// - `.mixed` → mostly classic, with the fun styles sprinkled in
    /// `excluding` is never returned, so tapping again always gives a new one.
    static func random(style: QuoteStyle,
                       matching categories: Set<QuoteCategory>,
                       excluding: String? = nil,
                       code: String) -> String {
        var pool: [String]
        switch style {
        case .classic:
            pool = classicPool(matching: categories, code: code)
        case .dad, .anti, .vong, .festive:
            pool = stylePool(style.resolved(), code: code)
            if pool.isEmpty { pool = classicPool(matching: categories, code: code) }
        case .mixed:
            // Classic dominates; a handful from each fun style adds spice.
            pool = classicPool(matching: categories, code: code)
            for s in [QuoteStyle.dad, .anti, .vong] {
                pool += Array(stylePool(s, code: code).shuffled().prefix(3))
            }
            // In season, the mix gets a festive sprinkle too.
            if Season.isWinterEdition() {
                pool += Array(stylePool(.festive, code: code).shuffled().prefix(4))
            }
        }
        if pool.isEmpty { pool = all(code) }
        if let excluding {
            let filtered = pool.filter { $0 != excluding }
            if !filtered.isEmpty { pool = filtered }
        }
        return pool.randomElement() ?? random(code)
    }

    /// Backwards-compatible overload (classic/mixed scene behaviour).
    static func random(matching categories: Set<QuoteCategory>,
                       excluding: String? = nil,
                       code: String) -> String {
        random(style: .mixed, matching: categories, excluding: excluding, code: code)
    }
}

// MARK: - QuoteCycler
// Per-image quote history. Guarantees each quote appears only once until the
// pool is exhausted (then it starts a fresh cycle), and remembers the order so
// the editor can step back to the previous quote (e.g. on a shake).

struct QuoteCycler {
    private var used: Set<String> = []
    private var history: [String] = []
    private var pos: Int = -1

    /// Whether stepping back is currently possible.
    var canGoBack: Bool { pos > 0 }

    /// Picks the next quote, avoiding any already shown this session.
    mutating func next(style: QuoteStyle,
                       matching categories: Set<QuoteCategory>,
                       current: String?,
                       code: String) -> String {
        var text = current ?? ""
        var foundFresh = false
        for _ in 0..<60 {
            let candidate = QuoteStore.random(style: style, matching: categories,
                                              excluding: current, code: code)
            if !used.contains(candidate) {
                text = candidate
                foundFresh = true
                break
            }
            text = candidate
        }
        // Every quote has been shown once → start a new cycle.
        if !foundFresh { used.removeAll() }
        used.insert(text)

        // If we had stepped back, drop the forward history before branching.
        if pos < history.count - 1, pos >= 0 {
            history.removeSubrange((pos + 1)...)
        }
        history.append(text)
        pos = history.count - 1
        return text
    }

    /// Steps back to the previously shown quote, if any.
    mutating func previous() -> String? {
        guard pos > 0 else { return nil }
        pos -= 1
        return history[pos]
    }
}
