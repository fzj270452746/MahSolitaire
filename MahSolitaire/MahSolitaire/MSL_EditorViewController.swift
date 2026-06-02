//
//  MSL_EditorViewController.swift
//  Mahjong Solitaire: Dragon's Match
//
//  简单关卡编辑器。在一个网格上点选/取消每个槽位是否放牌（单层为主，
//  可切换层 0~4 叠放），保存为本地布局。保存的布局牌数为偶数方可用于生成。
//  通过 MSL_BoardManager 的逆向移除生成，保证用户自制关卡也可解。
//

import UIKit

final class MSL_EditorViewController: UIViewController {

    private let cols = 10
    private let rows = 12
    private var currentLayer = 0
    private let maxLayers = 5

    // 每层的选中槽位（栅格坐标 col,row → 是否放牌）。半格坐标 = col*2, row*2。
    private var grid: [Int: Set<[Int]>] = [:]   // layer → set of [col,row]

    private var gridView: UIView!
    private var cells: [[UIButton]] = []
    private var layerLabel: UILabel!
    private var countLabel: UILabel!

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MSL_Theme.crimson
        for l in 0..<maxLayers { grid[l] = [] }
        MSL_buildChrome()
        MSL_buildGrid()
        MSL_refresh()
    }

    private func MSL_buildChrome() {
        let title = UILabel()
        title.text = "Level Editor"
        title.font = .systemFont(ofSize: 22, weight: .black)
        title.textColor = MSL_Theme.goldHi
        title.textAlignment = .center
        title.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(title)

        layerLabel = UILabel()
        layerLabel.font = .systemFont(ofSize: 16, weight: .bold)
        layerLabel.textColor = .white
        layerLabel.textAlignment = .center
        layerLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(layerLabel)

        countLabel = UILabel()
        countLabel.font = .systemFont(ofSize: 14)
        countLabel.textColor = MSL_Theme.gold
        countLabel.textAlignment = .center
        countLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(countLabel)

        let back = MSL_chromeButton("≪ Back", #selector(MSL_back))
        let layerDown = MSL_chromeButton("Layer −", #selector(MSL_layerDown))
        let layerUp = MSL_chromeButton("Layer +", #selector(MSL_layerUp))
        let clear = MSL_chromeButton("Clear", #selector(MSL_clearLayer))
        let play = MSL_chromeButton("Play ▶", #selector(MSL_playCustom))
        let save = MSL_chromeButton("Save", #selector(MSL_save))

        let topBar = UIStackView(arrangedSubviews: [back, layerDown, layerUp, clear])
        topBar.axis = .horizontal; topBar.spacing = 8; topBar.distribution = .fillEqually
        topBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(topBar)

        let bottomBar = UIStackView(arrangedSubviews: [play, save])
        bottomBar.axis = .horizontal; bottomBar.spacing = 12; bottomBar.distribution = .fillEqually
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bottomBar)

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: safe.topAnchor, constant: 10),
            title.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            layerLabel.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 6),
            layerLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            countLabel.topAnchor.constraint(equalTo: layerLabel.bottomAnchor, constant: 2),
            countLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            topBar.topAnchor.constraint(equalTo: countLabel.bottomAnchor, constant: 10),
            topBar.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 12),
            topBar.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -12),
            topBar.heightAnchor.constraint(equalToConstant: 40),

            bottomBar.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -16),
            bottomBar.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 24),
            bottomBar.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -24),
            bottomBar.heightAnchor.constraint(equalToConstant: 50)
        ])
    }

    private func MSL_chromeButton(_ t: String, _ sel: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(t, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        b.setTitleColor(MSL_Theme.ink, for: .normal)
        b.backgroundColor = MSL_Theme.gold
        b.layer.cornerRadius = 10
        b.addTarget(self, action: sel, for: .touchUpInside)
        return b
    }

    private func MSL_buildGrid() {
        gridView = UIView()
        gridView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(gridView)
        NSLayoutConstraint.activate([
            gridView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            gridView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 20),
            gridView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.92),
            gridView.heightAnchor.constraint(equalTo: gridView.widthAnchor, multiplier: CGFloat(rows) / CGFloat(cols))
        ])
        view.layoutIfNeeded()

        let cellW = gridView.bounds.width / CGFloat(cols)
        let cellH = gridView.bounds.height / CGFloat(rows)
        for r in 0..<rows {
            var rowCells: [UIButton] = []
            for c in 0..<cols {
                let b = UIButton(type: .custom)
                b.frame = CGRect(x: CGFloat(c)*cellW + 1, y: CGFloat(r)*cellH + 1, width: cellW-2, height: cellH-2)
                b.layer.cornerRadius = 4
                b.layer.borderWidth = 1
                b.layer.borderColor = UIColor(white: 1, alpha: 0.2).cgColor
                b.tag = r * cols + c
                b.addTarget(self, action: #selector(MSL_toggleCell(_:)), for: .touchUpInside)
                gridView.addSubview(b)
                rowCells.append(b)
            }
            cells.append(rowCells)
        }
    }

    @objc private func MSL_toggleCell(_ sender: UIButton) {
        let r = sender.tag / cols, c = sender.tag % cols
        let key = [c, r]
        if grid[currentLayer]!.contains(key) { grid[currentLayer]!.remove(key) }
        else { grid[currentLayer]!.insert(key) }
        MSL_AnimationFactory.MSL_impact(.light)
        MSL_refresh()
    }

    private func MSL_refresh() {
        layerLabel.text = "Layer \(currentLayer) / \(maxLayers - 1)"
        let total = grid.values.reduce(0) { $0 + $1.count }
        countLabel.text = "Total tiles: \(total) (must be even)"
        for r in 0..<rows {
            for c in 0..<cols {
                let here = grid[currentLayer]!.contains([c, r])
                let below = (0..<currentLayer).contains { grid[$0]!.contains([c, r]) }
                let cell = cells[r][c]
                if here {
                    cell.backgroundColor = MSL_Theme.gold
                } else if below {
                    cell.backgroundColor = UIColor(white: 1, alpha: 0.12)   // 下层有牌的提示
                } else {
                    cell.backgroundColor = UIColor(white: 0, alpha: 0.25)
                }
            }
        }
    }

    @objc private func MSL_layerUp() { if currentLayer < maxLayers - 1 { currentLayer += 1; MSL_refresh() } }
    @objc private func MSL_layerDown() { if currentLayer > 0 { currentLayer -= 1; MSL_refresh() } }
    @objc private func MSL_clearLayer() { grid[currentLayer] = []; MSL_refresh() }
    @objc private func MSL_back() { dismiss(animated: true) }

    // MARK: - 构造布局

    private func MSL_buildLayout(named name: String) -> MSL_Layout? {
        var slots: [MSL_Slot] = []
        for l in 0..<maxLayers {
            for key in grid[l]! {
                slots.append(MSL_Slot(layer: l, x: key[0] * 2, y: key[1] * 2))
            }
        }
        guard slots.count >= 2 else { return nil }
        if slots.count % 2 != 0 { slots.removeLast() }   // 保证偶数
        return MSL_Layout(name: name, slots: slots)
    }

    @objc private func MSL_playCustom() {
        guard let layout = MSL_buildLayout(named: "Custom") else {
            MSL_alert("Place at least 2 tiles before playing."); return
        }
        let game = MSL_GameViewController(layout: layout, seed: nil, title: "Custom Level")
        game.modalPresentationStyle = .fullScreen
        present(game, animated: true)
    }

    @objc private func MSL_save() {
        let total = grid.values.reduce(0) { $0 + $1.count }
        guard total >= 2 else { MSL_alert("Place at least 2 tiles before saving."); return }
        let ac = UIAlertController(title: "Save Layout", message: "Enter a name", preferredStyle: .alert)
        ac.addTextField { $0.placeholder = "My Level" }
        ac.addAction(UIAlertAction(title: "Save", style: .default) { [weak self, weak ac] _ in
            guard let self = self else { return }
            let name = (ac?.textFields?.first?.text?.isEmpty == false) ? ac!.textFields!.first!.text! : "My Level"
            if let layout = self.MSL_buildLayout(named: name) {
                MSL_BoardManager.MSL_saveLayout(layout)
                self.MSL_alert("Saved: \(name) (\(layout.tileCount) tiles)")
            }
        })
        ac.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(ac, animated: true)
    }

    private func MSL_alert(_ msg: String) {
        let a = UIAlertController(title: nil, message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        present(a, animated: true)
    }
}
