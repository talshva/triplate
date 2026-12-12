import Foundation

/// How hard each three-digit number is to find, from counting every vehicle in the registry
/// (Dec 2026, 4.72 million): old plates' middle three plus new plates' first and last three.
enum NumberOdds {
    /// One character per number 000 to 999: its find points divided by 5, in base 62.
    /// Points are about 1 for every 10 cars a player would have to see (5 to 245).
    private static let code = "G1111EKKKLKLMLMMMMMMLMKLLMMMLLKMMMMMMMLLKMLMMLLMLMKLMMKLNMMMMLLKLMMMMMLLMMKMLLMLLLLLLLLMKLLMLMLMNLLLH1111Enhgfkggggihhfhhhggijlljjjhgghijhikkkkljkkihggihgghhhhhgghggghgggfgggghhfhhihiiihhhggihhhhhhgghg1111igjjkjjkjlkhhhhghgjjkjjkjgghefhhihhhiikggghgiljkkhghhighhjkjjhhihikkkkihikihghflkjjjknljkgghghhh1111iglgghgihgkhokjjjkmnolkihhjkggggggijijkmhhggjghoijkkjhhiiggghgiijkkjihhhkkgikjjkjihggghhihhghgig1111fgggggghijikihhghghgghghgghggghhghhhhjhgjkjligggghhggggihghhjijhhghhkkjhjopijnlljhkjkkjkhkkkhhif1111fhggjhgggghgggggggghhgggihhihgghihgghgggggggghhgikhiggggggggiljihhhkllmiighijnjjggihhghhgggghhhg1111fgggggiighgkjkiihgjiggggfgghjkhggggggghghgggiigijlljjihgggggikgghgggjhiimhhhhghifhhpjjkkllklklli1111giggiggkghikmjihjggkhlkhojhgggjhhhhgggjhhgihiggihigkijjihgghighihjjjhgiihkkjkkjkjmjjkqjlkjjkmlji1111fhghhjgggggjhhghijkijjhhgihjhghggghkjjihhiighhhkonkhgghhgggiliggghjkjhgghjhghhhgiljihijjqqnjkjkx1111wAyzAzzAzzzACAzzAyzyzzxyyyyyyyyyzAzxxxwGKLLLLLMLKMKKLKLLLKLKLJKLKKLLMLLLKLKLLLLLKKLMLLKLLKKMMKF"
    private static let alphabet = Array("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")

    private static let points: [Int] = code.map { ch in (alphabet.firstIndex(of: ch) ?? 18) * 5 }

    /// Points for finding this number (the median is 90).
    static func findPoints(_ number: Int) -> Int {
        guard number >= 0, number < points.count else { return 90 }
        return max(5, points[number])
    }

    /// About how many cars a player would see before one carries this number.
    static func oneIn(_ number: Int) -> Int {
        findPoints(number) * 10
    }
}
