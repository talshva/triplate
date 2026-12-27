import Foundation

/// How many registered vehicles carry each three-digit number (000 to 999) where it counts:
/// the middle three of an old plate, or the first or last three of a new one.
/// Counted from the whole registry in December 2026.
enum NumberStats {
    /// Every vehicle counted.
    static let builtInTotal = 4_726_462

    /// Every vehicle counted, from the latest downloaded statistics when there are any.
    static var total: Int { RemoteStats.current?.total ?? builtInTotal }

    /// Vehicles per number, 000 to 999.
    static var cars: [Int] {
        let three = RemoteStats.current?.cars ?? builtInCars
        // Whoever plays with three digits only gets the odds, and the points, of the harder hunt.
        return GameStore.classicOnly ? three : early + three.dropFirst(100)
    }

    /// 000 to 099: these also count as a pair between the dashes (15-482-37 is 015).
    private static var early: [Int] { RemoteStats.current?.early ?? builtInEarly }
    private static let builtInEarly: [Int] = [
        36829, 107654, 100030, 105803, 100137, 31846, 31469, 31398, 45934, 37500, 53950, 114464, 98390, 86204, 65953, 63153, 55047, 53842, 49392, 49249,
        50665, 48980, 50177, 52632, 53241, 49973, 104615, 55078, 65260, 53330, 112893, 122839, 112750, 120237, 118785, 56243, 55064, 126583, 129030, 126733,
        54564, 55274, 53795, 54198, 54770, 54492, 54218, 54091, 54399, 53809, 60952, 63356, 109284, 89972, 110531, 94007, 65713, 66894, 72744, 70242,
        75640, 78303, 83944, 85806, 90891, 91183, 100774, 89833, 91851, 88241, 91783, 104471, 92305, 99292, 109160, 102628, 112934, 57749, 99615, 110286,
        84330, 75308, 56968, 56743, 77640, 83324, 71922, 68473, 57614, 63725, 55137, 53154, 53434, 53272, 52599, 52325, 52112, 53266, 52796, 51771
    ]

    static let builtInCars: [Int] = [
        2235, 72565, 67072, 72613, 67786, 2376, 2065, 2064, 2035, 2024, 2035, 2003, 1966, 2017, 1983, 1976, 1981, 1985, 1976, 1980,
        1995, 1968, 2049, 1994, 2003, 1952, 1989, 1966, 1999, 2020, 2043, 1982, 1979, 1988, 1974, 1981, 1986, 1970, 1993, 2014,
        2038, 1981, 2016, 1971, 1988, 2020, 2007, 1989, 2001, 1987, 2051, 2004, 1968, 1980, 2036, 2007, 1948, 1957, 1981, 1973,
        1990, 2000, 2003, 2040, 2022, 1973, 1988, 1975, 1983, 1957, 2026, 2020, 1962, 1968, 2037, 1977, 2026, 1993, 1958, 2003,
        1998, 2006, 1998, 1999, 1994, 2000, 2004, 1977, 2043, 2010, 2018, 1985, 1992, 1977, 1997, 1952, 1949, 2005, 2017, 2008,
        2206, 72490, 67292, 72381, 67973, 2342, 4078, 5624, 5743, 6123, 4837, 5978, 5740, 5847, 5898, 5177, 5655, 5718, 6380, 5702,
        5642, 5628, 5858, 5939, 5375, 5059, 4469, 4571, 4880, 5044, 4943, 5543, 5744, 5746, 5697, 5248, 4905, 5637, 5204, 4685,
        4773, 4768, 4826, 4576, 4859, 4740, 4789, 5387, 5522, 6063, 5732, 5290, 5721, 5730, 5776, 5645, 5639, 5664, 5698, 5722,
        5792, 5831, 5664, 5797, 5842, 5736, 5707, 5759, 5783, 5764, 6100, 5770, 5763, 5801, 5783, 5726, 5529, 6224, 5714, 5532,
        5115, 5645, 5301, 5194, 5351, 5411, 5662, 5580, 5744, 5737, 5396, 5562, 5415, 5500, 5629, 5711, 5553, 5734, 6082, 5688,
        5876, 75909, 70929, 76184, 71765, 5110, 5802, 4866, 4976, 4728, 5024, 5092, 4816, 4947, 4540, 4680, 5542, 5728, 5606, 5688,
        5734, 5619, 6049, 4960, 5045, 4619, 4997, 4856, 4833, 4930, 5795, 5813, 5555, 6828, 6455, 5506, 5692, 5158, 5691, 5636,
        5722, 5381, 5336, 4795, 5843, 5809, 5891, 5439, 5739, 5346, 4507, 4998, 4747, 4737, 5603, 5747, 5693, 5594, 5392, 5738,
        5440, 5555, 4922, 4733, 4862, 5032, 5669, 5695, 5371, 5577, 5137, 4755, 4645, 4704, 4843, 5153, 5590, 5146, 4767, 5296,
        5700, 5801, 5693, 6100, 4594, 4828, 4935, 4933, 4970, 4665, 4149, 4603, 4869, 4692, 5735, 5785, 5657, 5750, 5618, 5590,
        5528, 76094, 70710, 76237, 71757, 5228, 5786, 4602, 5756, 5768, 5727, 5787, 5159, 5723, 5783, 4638, 5606, 3968, 4828, 4934,
        5002, 4858, 4671, 4282, 4042, 3950, 4602, 4709, 5307, 5520, 5499, 5021, 4772, 6060, 5783, 5831, 5857, 5742, 5748, 5400,
        4871, 5215, 4880, 4701, 4387, 5695, 5552, 5785, 5787, 4851, 5826, 5720, 3979, 5200, 4895, 4707, 4791, 4890, 5626, 5684,
        5378, 5276, 5758, 5827, 5792, 5679, 5740, 5389, 5395, 5059, 4766, 4699, 4849, 5182, 5643, 5647, 5460, 4752, 4776, 5894,
        5278, 4742, 4861, 4873, 4824, 5011, 5268, 5504, 5742, 5740, 5789, 5522, 5535, 5233, 5425, 5503, 5748, 5650, 5761, 5364,
        5948, 76199, 70861, 76243, 71514, 6123, 5768, 5794, 5814, 5767, 5796, 5811, 5601, 5184, 4887, 5110, 4656, 5311, 5459, 5641,
        5747, 5711, 5795, 5720, 5825, 5738, 5617, 5894, 5650, 5784, 5822, 5704, 5873, 5788, 5891, 5527, 5599, 5739, 5660, 5513,
        5459, 5509, 4860, 5522, 5976, 4926, 4648, 4866, 4606, 5312, 5800, 5828, 5793, 5780, 5494, 5408, 5814, 5876, 5843, 5781,
        5337, 5727, 5858, 5596, 5518, 4884, 5115, 4955, 5514, 5643, 5880, 5568, 5621, 4763, 4798, 4986, 5637, 4916, 3960, 3846,
        5309, 4970, 4027, 4438, 4588, 5064, 5721, 4754, 4916, 4809, 4612, 4892, 4707, 5651, 4772, 4822, 4811, 5654, 5603, 5300,
        6113, 76080, 70881, 76049, 71713, 6180, 5727, 5831, 6085, 5087, 5595, 5755, 5801, 5813, 5765, 5714, 5753, 5819, 5892, 5850,
        5758, 5791, 5759, 5793, 5723, 5625, 5744, 5768, 5767, 5305, 5726, 5662, 5309, 5524, 5769, 5809, 5478, 5199, 5728, 5790,
        6033, 5612, 5827, 5797, 5807, 5828, 5775, 5781, 5800, 5775, 5510, 5526, 5787, 5298, 4799, 5567, 5319, 5890, 5869, 5806,
        5809, 5811, 5993, 5743, 5734, 5144, 4520, 4849, 5217, 5467, 5490, 5541, 4839, 4468, 4593, 4382, 5399, 5396, 5918, 5720,
        5382, 4935, 4115, 5034, 4914, 5812, 5733, 5374, 5716, 5529, 5853, 5585, 5618, 5889, 5821, 5839, 5892, 5618, 5438, 5711,
        6079, 76391, 70524, 76266, 71706, 6108, 5828, 5777, 5735, 5747, 5936, 5181, 5377, 5841, 5500, 5797, 4669, 4956, 4660, 5130,
        5361, 5683, 5914, 4868, 5235, 5770, 5791, 5745, 5827, 6247, 5835, 5837, 5441, 4869, 4647, 5574, 5743, 5765, 5810, 5771,
        5735, 5798, 5736, 5700, 5809, 5706, 5765, 5764, 5800, 5172, 5334, 5774, 5293, 4896, 4537, 4552, 4994, 4880, 5202, 5501,
        5730, 5804, 5898, 5860, 5798, 5359, 4802, 5827, 5753, 5541, 5879, 5820, 5871, 5100, 5448, 5144, 5171, 4356, 5600, 5699,
        5722, 5612, 5783, 5432, 5160, 6322, 5449, 5649, 3852, 5006, 4973, 4758, 4769, 4606, 4468, 4731, 4583, 4773, 4422, 4531,
        5250, 76052, 70059, 76146, 71719, 6082, 5363, 5837, 5830, 5398, 5807, 5803, 4832, 5785, 5628, 5127, 4837, 4358, 4888, 5248,
        5669, 4909, 5865, 5876, 4838, 5550, 4452, 4707, 5405, 3959, 5039, 5567, 5879, 5809, 5802, 5007, 5635, 5611, 5622, 5725,
        5815, 5782, 5741, 5048, 5729, 5690, 5744, 5205, 5405, 5398, 5800, 5844, 5134, 5576, 5331, 5839, 4747, 5367, 4919, 4914,
        5310, 5497, 5850, 5779, 5671, 5359, 5792, 5697, 5273, 5692, 5106, 4860, 4881, 5420, 5831, 5382, 5179, 5423, 4805, 4786,
        4868, 4813, 4762, 4907, 4832, 4955, 4294, 5062, 5107, 4755, 3624, 5045, 4492, 4710, 4886, 4861, 4717, 4354, 4555, 4873,
        5140, 76248, 70567, 76221, 71846, 6161, 5720, 5774, 5695, 5640, 4898, 5822, 5805, 5853, 5749, 5835, 4897, 5435, 5632, 6019,
        5522, 5382, 5065, 4833, 5396, 4862, 4869, 5518, 5612, 5825, 5288, 5544, 5062, 5726, 5841, 5453, 5842, 5878, 5824, 5663,
        4620, 5049, 5052, 5274, 5678, 5554, 5295, 5375, 5750, 5642, 5585, 5548, 4696, 3990, 4196, 4709, 5693, 5833, 5807, 5668,
        5588, 5794, 5788, 5747, 5280, 4545, 5302, 5821, 5808, 5864, 5507, 4903, 4847, 4899, 5503, 5900, 5829, 5589, 5076, 5420,
        5849, 5439, 5609, 5713, 5734, 5160, 4565, 5045, 5237, 5600, 5235, 4995, 4977, 3707, 3626, 4195, 4942, 4812, 4870, 4750,
        2884, 72865, 67789, 73117, 68610, 2997, 2616, 2750, 2719, 2659, 2701, 2675, 2633, 2672, 2665, 2670, 2633, 2503, 2596, 2714,
        2688, 2619, 2782, 2697, 2766, 2739, 2688, 2832, 2781, 2758, 2748, 2770, 2761, 2786, 2809, 2774, 2819, 2717, 2608, 2724,
        2827, 2905, 2902, 2959, 2275, 2056, 2013, 2007, 2011, 2010, 2013, 1987, 2025, 2038, 1966, 2037, 2063, 2018, 2049, 2020,
        2003, 2024, 2036, 2011, 2051, 1996, 2079, 2061, 2022, 2052, 2046, 2018, 2003, 1959, 1995, 2029, 2016, 2037, 2018, 2035,
        2018, 2013, 2008, 2026, 2024, 2042, 2063, 2000, 1984, 2023, 2001, 2058, 2000, 2027, 2065, 2071, 1988, 1953, 2062, 2279
    ]

    /// The most common brand among the cars that carry each number (registry scan, December 2026).
    /// One letter per number, 000 to 999, indexing `brandsHe` / `brandsEn`.
    private static let brandCodes = "ABBBCDDDDDDDDDDDADDDDDDDAADDDDDDDDDADADADDADDDDDDADDADDDDDDADADDDADDADDADADDDDDADDDDDDDDDDAADADDDADDABBBCADEFFGDHIHHCJHHHKFFFDBBBBBFFFFFBBBBBBLBBBBBBDDDAAADMHHHHHKKKKKKLBBBBBBBBBBNHOBBBBAABBBBPHHQHHHHHBBBCRMGGFGGGGDDDDDDDDDDDDSGFGHHFFFFFHHNNNFFFFFFFHTBBBBBBBBBBFMFUVBBBBBHHHHHHHHHHAWLSFFFRRBBBBBBBGBMABBBCAAAEEHHRRNNHHHHFFFDDDCODCCDCAAGADAAHDHACCCCFFFFFBLRRHHHBBKLLHHLNNTFFFFAXGGGMGGDMDDDECCCNNCAHHEKLBBBCBBBBBBBBBBMBBBBHHBYBBBBBDDDDDDDBBBBBBBBDBZADGGGFFDDDDDDDDDDHHFDDDCCFFUNFMUHTHHMHLLC0SFFFFFCFDNNDBBBCBBCBKKKKKKHHHAHLLBLBBBBBHBHHHHKKKHHHHHHHHFBBBBBRRRIHHHHFLLNNDFCCFCRHHHIHFEWWWFWWHFHDDDADAGAAGAAFFBBCBFBBAMFALBEEEGGGNNNHHHHBBHHHHHLLLHFFBBBBBBBBBBBBBBBGGGGGHHDFFDDVNNCCDDDAABBBBBBBBBBBBBBABBBBBBBBBBBCBFFFBBBBBHKHGGGTTLLLLAGHHDHABLBKBBDEBBADDFDFRRRGMRRFDDMLLLLHHHNFFKZKKHEHIHHHHHHHHHHH1HFGGAGGVAANBBBCLCCTFFFBBBBFBBBAHDDDDDLLLNNHOHHHHEFDHHBBDBBBBBKBAABLLBBBBBBBDEDWCDKKKKRRHHHHHHRHHH2IAKADDDDDDDDABBBCAAAAAAAAAAAAFFFFFFFFFFAAFFFFFFFFFFFFFFFAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHAAAAAAAAAAAAAAAAAAD"
    private static let codeLetters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
    private static let brandsHe = ["מאזדה", "קיה", "צ'רי", "טויוטה", "טסלה", "סקודה", "סוזוקי", "יונדאי", "מרצדס", "אקספנג", "מיצובישי", "BYD", "ג'ילי", "סובארו", "רנו", "ג'אק", "קרייזלר", "MG", "פיג'ו", "שברולט", "איסוזו", "ניסאן", "ג'אקו", "דונגפנג", "רובר", "סיאט", "סיטרואן", "הונדה", "לנדרובר"]
    private static let brandsEn = ["Mazda", "Kia", "Chery", "Toyota", "Tesla", "Skoda", "Suzuki", "Hyundai", "Mercedes", "Xpeng", "Mitsubishi", "BYD", "Geely", "Subaru", "Renault", "JAC", "Chrysler", "MG", "Peugeot", "Chevrolet", "Isuzu", "Nissan", "Jaecoo", "Dongfeng", "Rover", "Seat", "Citroën", "Honda", "Land Rover"]

    /// The brand most cars with this number are made by.
    static func topBrand(_ number: Int) -> (he: String, en: String)? {
        if let remote = RemoteStats.current {
            guard number >= 0, number < remote.topBrand.count else { return nil }
            let brand = remote.brands[remote.topBrand[number]]
            return (brand.he, brand.en)
        }
        let codes = Array(brandCodes)
        guard number >= 0, number < codes.count,
              let i = codeLetters.firstIndex(of: codes[number]), i < brandsHe.count else { return nil }
        return (brandsHe[i], brandsEn[i])
    }

    /// Position of a number when all 1,000 are sorted from rarest (1) to most common (1,000).
    /// Difficulty 1 (very easy) to 5 (very hard), by the share of the registry that carries the
    /// number, so it keeps working as the registry grows.
    static func difficulty(_ number: Int) -> Int {
        let perMillion = Double(carsWith(number)) / max(Double(total), 1) * 1_000_000
        switch perMillion {
        case ..<508: return 5    // < ~2,500 of 4.92M (010-099, 950-999)
        case ..<915: return 4    // < ~4,500 (900-949, rare 1xx-8xx)
        case ..<1179: return 3   // < ~5,800
        case ..<4065: return 2   // < ~20,000
        default: return 1        // x01-x05
        }
    }

    static func rarityRank(_ number: Int) -> Int {
        let count = carsWith(number)
        let all = cars
        return all.filter { $0 < count }.count + 1
    }

    /// Vehicles that carry this number.
    /// Points for finding a number, by its difficulty: small round steps (a lap is about 110,000).
    static let pointsByDifficulty = [1: 50, 2: 80, 3: 100, 4: 150, 5: 200]
    static func points(_ number: Int) -> Int { pointsByDifficulty[difficulty(number)] ?? 100 }

    static func carsWith(_ number: Int) -> Int {
        guard number >= 0, number < cars.count else { return 0 }
        return cars[number]
    }

    /// About one car in this many carries the number.
    static func oneIn(_ number: Int) -> Int {
        let count = carsWith(number)
        return count > 0 ? Int((Double(total) / Double(count)).rounded()) : 0
    }
}
