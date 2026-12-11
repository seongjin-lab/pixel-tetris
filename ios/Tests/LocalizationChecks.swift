import Foundation

@main
enum LocalizationChecks {
    static func main() {
        let root = CommandLine.arguments[1]
        let samples = ["ko":"새 게임", "en":"New Game", "ja":"新規ゲーム", "zh-Hans":"新游戏", "zh-Hant":"新遊戲"]
        for (language, expected) in samples {
            let bundle = Bundle(path: root + "/" + language + ".lproj")!
            precondition(L10n.lookup("새 게임", table: "Home", bundle: bundle) == expected)
            precondition(L10n.lookup("보유 코인 %lld", table: "Home", arguments: [Int64(12)], bundle: bundle).contains("12"))
        }
        let korean = Bundle(path: root + "/ko.lproj")!
        precondition(L10n.lookup("테스트 %lld", table: "Home", arguments: [Int64(3)], bundle: korean) == "테스트 3")
        print("Five native localization resource bundles and formatted coin counts passed")
    }
}
