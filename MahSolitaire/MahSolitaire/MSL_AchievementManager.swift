
import UIKit

struct MSL_Achievement: Codable {
    let id: String
    let title: String
    let detail: String
    var unlocked: Bool
}

final class MSL_AchievementManager {

    static let shared = MSL_AchievementManager()

    private let coinsKey = "MSL_coins"
    private let gemsKey = "MSL_gems"
    private let achKey = "MSL_achievements"

    private(set) var achievements: [MSL_Achievement]

    private init() {
        // 载入或初始化成就清单。
        if let data = UserDefaults.standard.data(forKey: achKey),
           let saved = try? JSONDecoder().decode([MSL_Achievement].self, from: data) {
            achievements = saved
        } else {
            achievements = MSL_AchievementManager.MSL_defaultAchievements()
        }
    }

    // MARK: - 货币

    var MSL_coins: Int {
        get { UserDefaults.standard.integer(forKey: coinsKey) }
        set { UserDefaults.standard.set(max(0, newValue), forKey: coinsKey) }
    }
    var MSL_gems: Int {
        get { UserDefaults.standard.integer(forKey: gemsKey) }
        set { UserDefaults.standard.set(max(0, newValue), forKey: gemsKey) }
    }

    func MSL_reward(coins: Int, gems: Int) {
        MSL_coins += coins
        MSL_gems += gems
    }

    func MSL_spendCoins(_ amount: Int) -> Bool {
        guard MSL_coins >= amount else { return false }
        MSL_coins -= amount
        return true
    }

    // MARK: - 成就解锁

    /// 解锁某成就，返回是否为本次新解锁。
    @discardableResult
    func MSL_unlock(_ id: String) -> Bool {
        guard let idx = achievements.firstIndex(where: { $0.id == id }) else { return false }
        guard !achievements[idx].unlocked else { return false }
        achievements[idx].unlocked = true
        MSL_persist()
        MSL_reward(coins: 100, gems: 1)   // 解锁奖励
        return true
    }

    func MSL_isUnlocked(_ id: String) -> Bool {
        achievements.first(where: { $0.id == id })?.unlocked ?? false
    }

    private func MSL_persist() {
        if let data = try? JSONEncoder().encode(achievements) {
            UserDefaults.standard.set(data, forKey: achKey)
        }
    }

    // MARK: - 成就 ID 常量

    enum ID {
        static let firstClear = "first_clear"
        static let combo10 = "combo_10"
        static let breath3 = "breath_3"
        static let speed30 = "speed_30"
        static let noRewind = "no_rewind"
    }

    private static func MSL_defaultAchievements() -> [MSL_Achievement] {
        [
            MSL_Achievement(id: ID.firstClear, title: "First Dragon Master", detail: "Clear your first game", unlocked: false),
            MSL_Achievement(id: ID.combo10, title: "Combo x10", detail: "Match 10 pairs in a row in one game", unlocked: false),
            MSL_Achievement(id: ID.breath3, title: "Triple Breath", detail: "Use Dragon Breath 3 times in one game", unlocked: false),
            MSL_Achievement(id: ID.speed30, title: "Swift as Wind", detail: "Clear a game within 30 seconds", unlocked: false),
            MSL_Achievement(id: ID.noRewind, title: "No Rewind", detail: "Clear a game without using Rewind", unlocked: false)
        ]
    }

    // MARK: - 成就列表界面

    func MSL_makeViewController() -> UIViewController {
        return MSL_AchievementListViewController(manager: self)
    }
}

/// 成就列表（程序化 UI）。
final class MSL_AchievementListViewController: UIViewController {

    private let manager: MSL_AchievementManager
    init(manager: MSL_AchievementManager) {
        self.manager = manager
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MSL_Theme.crimson

        let title = UILabel()
        title.text = "Achievements"
        title.font = .systemFont(ofSize: 24, weight: .black)
        title.textColor = MSL_Theme.goldHi
        title.textAlignment = .center
        title.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(title)

        let currency = UILabel()
        currency.text = "🪙 \(manager.MSL_coins)    💎 \(manager.MSL_gems)"
        currency.font = .systemFont(ofSize: 16, weight: .semibold)
        currency.textColor = MSL_Theme.gold
        currency.textAlignment = .center
        currency.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(currency)

        let stack = UIStackView()
        stack.axis = .vertical; stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        for a in manager.achievements {
            stack.addArrangedSubview(MSL_card(a))
        }

        let close = UIButton(type: .system)
        close.setTitle("Close", for: .normal)
        close.setTitleColor(MSL_Theme.goldHi, for: .normal)
        close.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        close.translatesAutoresizingMaskIntoConstraints = false
        close.addTarget(self, action: #selector(MSL_close), for: .touchUpInside)
        view.addSubview(close)

        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            title.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            currency.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 10),
            currency.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.topAnchor.constraint(equalTo: currency.bottomAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            close.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            close.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])
    }

    private func MSL_card(_ a: MSL_Achievement) -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor(white: 0, alpha: a.unlocked ? 0.35 : 0.18)
        card.layer.cornerRadius = 12
        card.layer.borderWidth = 1.5
        card.layer.borderColor = (a.unlocked ? MSL_Theme.gold : UIColor(white: 1, alpha: 0.2)).cgColor

        let icon = UILabel()
        icon.text = a.unlocked ? "🐉" : "🔒"
        icon.font = .systemFont(ofSize: 28)
        icon.translatesAutoresizingMaskIntoConstraints = false

        let t = UILabel()
        t.text = a.title
        t.font = .systemFont(ofSize: 16, weight: .bold)
        t.textColor = a.unlocked ? MSL_Theme.goldHi : UIColor(white: 0.7, alpha: 1)
        t.translatesAutoresizingMaskIntoConstraints = false

        let d = UILabel()
        d.text = a.detail
        d.font = .systemFont(ofSize: 13)
        d.textColor = UIColor(white: 0.78, alpha: 1)
        d.numberOfLines = 0
        d.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(icon); card.addSubview(t); card.addSubview(d)
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            icon.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            t.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            t.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 14),
            t.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            d.topAnchor.constraint(equalTo: t.bottomAnchor, constant: 4),
            d.leadingAnchor.constraint(equalTo: t.leadingAnchor),
            d.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            d.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12)
        ])
        return card
    }

    @objc private func MSL_close() { dismiss(animated: true) }
}
