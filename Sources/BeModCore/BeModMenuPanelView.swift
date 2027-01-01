#if canImport(UIKit)
import UIKit

/// A small, self-contained panel for the current BeMod menu shell.
/// The Mods page intentionally reports that the runtime is not connected yet.
@MainActor
final class BeModMenuPanelView: UIView {
    private let store: BeModSettingsStore
    private var settings: BeModSettings
    private let titleLabel = UILabel()
    private let contentStack = UIStackView()
    private let scrollView = UIScrollView()
    private let closeButton = UIButton(type: .system)
    private var onClose: (() -> Void)?
    private var onSettingsChanged: ((BeModSettings) -> Void)?

    init(store: BeModSettingsStore = BeModSettingsStore(), onClose: (() -> Void)? = nil,
         onSettingsChanged: ((BeModSettings) -> Void)? = nil) {
        self.store = store
        self.settings = store.load()
        self.onClose = onClose
        self.onSettingsChanged = onSettingsChanged
        super.init(frame: .zero)
        configure()
        show(page: .mods)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("BeModMenuPanelView does not support storyboard construction")
    }

    func show(page: BeModMenuPage) {
        contentStack.arrangedSubviews.forEach {
            contentStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        titleLabel.text = page == .mods ? "Mods" : "Settings"
        if page == .mods {
            let status = makeLabel("Mod runtime is not connected yet.", size: 14, weight: .semibold)
            let detail = makeLabel(
                "This menu shell is ready for the runtime bridge. No mods are loaded or running.",
                size: 12,
                weight: .regular
            )
            detail.numberOfLines = 0
            detail.textColor = .secondaryLabel
            contentStack.addArrangedSubview(status)
            contentStack.addArrangedSubview(detail)
        } else {
            addSwitchRow(title: "Show menu shortcut", keyPath: \.showMenuShortcut)
            addSwitchRow(title: "Reopen last page", keyPath: \.reopenLastPage)
            addChoiceRow(title: "Menu size", values: ["Small", "Medium", "Large"],
                         selected: scaleIndex(settings.menuScale)) { [weak self] index in
                guard let self, let value = BeModMenuScale.allCases[safe: index] else { return }
                self.settings.menuScale = value
                self.persist()
            }
            addChoiceRow(title: "Log level", values: ["Errors", "Info", "Debug"],
                         selected: logIndex(settings.logLevel)) { [weak self] index in
                guard let self, let value = BeModLogLevel.allCases[safe: index] else { return }
                self.settings.logLevel = value
                self.persist()
            }
            addSwitchRow(title: "Save diagnostic log", keyPath: \.saveDiagnosticLog)
            let note = makeLabel("These settings affect BeMod's interface and diagnostics only.", size: 11, weight: .regular)
            note.numberOfLines = 0
            note.textColor = .tertiaryLabel
            contentStack.addArrangedSubview(note)
        }
        setNeedsLayout()
    }

    private func configure() {
        backgroundColor = UIColor.secondarySystemBackground.withAlphaComponent(0.97)
        layer.cornerRadius = 18
        layer.borderWidth = 1
        layer.borderColor = UIColor.separator.withAlphaComponent(0.5).cgColor
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 18
        layer.shadowOffset = CGSize(width: 0, height: 8)

        closeButton.setTitle("Close", for: .normal)
        closeButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        closeButton.addTarget(self, action: #selector(closePressed), for: .touchUpInside)

        titleLabel.font = .systemFont(ofSize: 19, weight: .bold)
        titleLabel.textColor = .label
        contentStack.axis = .vertical
        contentStack.alignment = .fill
        contentStack.distribution = .fill
        contentStack.spacing = 14
        scrollView.alwaysBounceVertical = false
        scrollView.showsVerticalScrollIndicator = true
        scrollView.addSubview(contentStack)

        addSubview(titleLabel)
        addSubview(closeButton)
        addSubview(scrollView)
        closeButton.accessibilityLabel = "Close BeMod menu"
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let inset: CGFloat = 18
        titleLabel.frame = CGRect(x: inset, y: 16, width: bounds.width - 100, height: 28)
        let closeSize = closeButtonSize
        closeButton.frame = CGRect(x: bounds.width - inset - closeSize.width, y: 14,
                                   width: closeSize.width, height: closeSize.height)
        let scrollFrame = CGRect(x: inset, y: 58,
                                 width: max(0, bounds.width - inset * 2),
                                 height: max(0, bounds.height - 74))
        scrollView.frame = scrollFrame
        let contentWidth = scrollFrame.width
        let fittingSize = contentStack.systemLayoutSizeFitting(
            CGSize(width: contentWidth, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        let contentHeight = max(scrollFrame.height, fittingSize.height)
        contentStack.frame = CGRect(x: 0, y: 0, width: contentWidth, height: contentHeight)
        scrollView.contentSize = CGSize(width: contentWidth, height: contentHeight)
    }

    private var closeButtonSize: CGSize { CGSize(width: 54, height: 30) }

    private func makeLabel(_ text: String, size: CGFloat, weight: UIFont.Weight) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = .label
        label.numberOfLines = 0
        return label
    }

    private func addSwitchRow(title: String, keyPath: WritableKeyPath<BeModSettings, Bool>) {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.distribution = .equalSpacing
        let label = makeLabel(title, size: 13, weight: .medium)
        let control = UISwitch()
        control.isOn = settings[keyPath: keyPath]
        control.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.settings[keyPath: keyPath] = control.isOn
            self.persist()
        }, for: .valueChanged)
        row.addArrangedSubview(label)
        row.addArrangedSubview(control)
        contentStack.addArrangedSubview(row)
    }

    private func addChoiceRow(title: String, values: [String], selected: Int,
                              onChange: @escaping (Int) -> Void) {
        let group = UIStackView()
        group.axis = .vertical
        group.spacing = 5
        group.addArrangedSubview(makeLabel(title, size: 12, weight: .medium))
        let control = UISegmentedControl(items: values)
        control.selectedSegmentIndex = min(max(0, selected), values.count - 1)
        control.addAction(UIAction { _ in onChange(control.selectedSegmentIndex) }, for: .valueChanged)
        group.addArrangedSubview(control)
        contentStack.addArrangedSubview(group)
    }

    private func scaleIndex(_ value: BeModMenuScale) -> Int {
        switch value { case .small: return 0; case .medium: return 1; case .large: return 2 }
    }

    private func logIndex(_ value: BeModLogLevel) -> Int {
        switch value { case .errors: return 0; case .info: return 1; case .debug: return 2 }
    }

    private func persist() {
        try? store.save(settings)
        onSettingsChanged?(settings)
    }

    @objc private func closePressed() { onClose?() }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
#endif
