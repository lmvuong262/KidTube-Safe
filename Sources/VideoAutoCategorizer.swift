import Foundation

// MARK: - Smart On-Device Video & Channel Auto-Categorizer (Vietnamese + English)

enum VideoAutoCategorizer {
    private static let rules: [(category: LearningCategory, strong: [String], regular: [String])] = [
        (
            .english,
            strong: [
                "phonics", "alphablocks", "alphabet", "tieng anh", "english", "vocabulary",
                "grammar", "pronunciation", "sight words", "esl", "phat am", "tu vung",
                "giao tiep tieng anh", "super simple songs", "english singsing", "nursery rhymes",
                "learn to read", "spelling", "abc song", "a to z"
            ],
            regular: [
                "words", "letters", "syllable", "reading", "dialogue", "conversation",
                "storytime", "storybook", "rhymes", "lullaby", "chu cai"
            ]
        ),
        (
            .science,
            strong: [
                "science", "experiment", "scishow", "khoa hoc", "thi nghiem", "dinosaur",
                "khung long", "solar system", "human body", "co the nguoi", "biology",
                "chemistry", "physics", "volcano", "dr binocs", "peekaboo kidz",
                "photosynthesis", "gravity", "electricity", "magnet", "bacteria", "dna"
            ],
            regular: [
                "animal", "animals", "dong vat", "plant", "thuc vat", "weather", "thoi tiet",
                "space", "vu tru", "planet", "hanh tinh", "ocean", "dai duong", "insect",
                "bug", "brain", "heart", "earth", "balloon", "water", "ice", "stem", "lab"
            ]
        ),
        (
            .math,
            strong: [
                "numberblocks", "math", "mathematics", "toan hoc", "toan tu duy", "toan tieu hoc",
                "addition", "subtraction", "multiplication", "division", "fraction", "fractions",
                "geometry", "algebra", "calculus", "phep tinh", "phan so", "hinh hoc",
                "bang cuu chuong", "dem so", "counting", "math antics", "3blue1brown"
            ],
            regular: [
                "number", "numbers", "count", "plus", "minus", "times", "shapes", "circle",
                "triangle", "square", "measure", "clock", "money", "cong tru", "nhan chia", "so dem"
            ]
        ),
        (
            .logic,
            strong: [
                "riddle", "riddles", "puzzle", "puzzles", "logic", "tu duy", "giai do",
                "brain teaser", "critical thinking", "problem solving", "ted-ed", "iq",
                "coding for kids", "scratch", "lap trinh", "chess", "co vua", "sudoku",
                "spot the difference", "tim diem khac biet", "duoi hinh bat chu"
            ],
            regular: [
                "solve", "mystery", "pattern", "patterns", "quy luat", "memory", "ghi nho",
                "dilemma", "strategy", "quiz", "challenge", "do vui", "thong minh", "trick"
            ]
        ),
        (
            .world,
            strong: [
                "geography", "dia ly", "history", "lich su", "nat geo", "national geographic",
                "kham pha the gioi", "countries", "quoc gia", "continents", "culture", "van hoa",
                "ancient", "civilization", "crashcourse", "space time", "astronomy", "thien van"
            ],
            regular: [
                "world", "the gioi", "travel", "du lich", "explore", "kham pha", "map",
                "ban do", "nature", "thien nhien", "wildlife", "forest", "mountain", "river",
                "desert", "museum", "flag", "co cac nuoc"
            ]
        ),
        (
            .lifeSkills,
            strong: [
                "ky nang song", "life skills", "manners", "le phep", "cam xuc", "emotions",
                "feelings", "an toan", "safety", "brush teeth", "danh rang", "wash hands",
                "rua tay", "tu lap", "independence", "kindness", "sharing", "chia se",
                "anti bullying", "giao thong", "phong chay"
            ],
            regular: [
                "habit", "thoi quen", "healthy", "ve sinh", "hygiene", "friend", "friendship",
                "tinh ban", "family", "gia dinh", "polite", "thank you", "sorry", "cam on",
                "xin loi", "bedtime", "routine", "help", "care"
            ]
        ),
        (
            .creativity,
            strong: [
                "how to draw", "drawing", "tap ve", "huong dan ve", "origami", "gap giay",
                "crafts", "thu cong", "diy", "painting", "to mau", "art for kids", "nghe thuat",
                "clay", "nan dat set", "playdoh", "lego", "piano", "guitar", "music lesson",
                "am nhac", "sang tao", "thedadlab"
            ],
            regular: [
                "draw", "paint", "color", "coloring", "craft", "create", "creative", "make",
                "build", "paper", "music", "song", "sing", "dance", "ve tranh", "nhay mua",
                "hat", "nhac thieu nhi", "handmade"
            ]
        )
    ]

    private static let tokenSeparators = CharacterSet.alphanumerics.inverted
    private static let viLocale = Locale(identifier: "vi_VN")

    static func classifyVideo(
        title: String,
        description: String? = nil,
        channelName: String = "",
        fallback: LearningCategory
    ) -> [LearningCategory] {
        let titleNorm = normalize(title)
        let rawDesc = description ?? ""
        let hasDesc = !rawDesc.isEmpty
        let hasChannel = !channelName.isEmpty
        let descNorm = hasDesc ? normalize(String(rawDesc.prefix(360))) : ""
        let channelNorm = hasChannel ? normalize(channelName) : ""

        // Pre-tokenize once per video for O(1) short-keyword lookup (skips empty fields!)
        let titleTokens = Set(titleNorm.components(separatedBy: tokenSeparators))
        let descTokens: Set<String> = hasDesc ? Set(descNorm.components(separatedBy: tokenSeparators)) : []
        let channelTokens: Set<String> = hasChannel ? Set(channelNorm.components(separatedBy: tokenSeparators)) : []

        var scores: [LearningCategory: Int] = [:]

        for rule in rules {
            var score = 0
            for kw in rule.strong {
                if matches(haystack: titleNorm, tokens: titleTokens, keyword: kw) { score += 4 }
                if hasDesc && matches(haystack: descNorm, tokens: descTokens, keyword: kw) { score += 2 }
                if hasChannel && matches(haystack: channelNorm, tokens: channelTokens, keyword: kw) { score += 2 }
            }
            for kw in rule.regular {
                if matches(haystack: titleNorm, tokens: titleTokens, keyword: kw) { score += 2 }
                if hasDesc && matches(haystack: descNorm, tokens: descTokens, keyword: kw) { score += 1 }
            }
            if score > 0 {
                scores[rule.category] = score
            }
        }

        let sorted = scores
            .filter { $0.value >= 2 }
            .sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                return lhs.key.rawValue < rhs.key.rawValue
            }

        guard let top = sorted.first else {
            return [fallback == .all ? .science : fallback]
        }

        var result: [LearningCategory] = [top.key]
        if sorted.count >= 2 {
            let second = sorted[1]
            if second.value >= 3 && second.value * 2 >= top.value {
                result.append(second.key)
            }
        }
        return result
    }

    static func inferChannelCategory(title: String, description: String = "") -> LearningCategory {
        let inferred = classifyVideo(title: title, description: description, channelName: title, fallback: .science)
        return inferred.first ?? .science
    }

    private static func normalize(_ input: String) -> String {
        let folded = input
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: viLocale)
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "d")
            .lowercased()
        return " \(folded) "
    }

    private static func matches(haystack: String, tokens: Set<String>, keyword: String) -> Bool {
        if keyword.contains(" ") || keyword.count >= 5 {
            return haystack.contains(keyword)
        }
        return tokens.contains(keyword)
    }
}
