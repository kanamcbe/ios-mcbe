#if canImport(UIKit)
import UIKit

/// A transparent, pass-through UIKit host for BeMod's floating in-game controls.
///
/// Attach this view above the Minecraft view and size it to the host view's
/// bounds. It only participates in hit-testing over visible BeMod controls;
/// gameplay touches elsewhere continue to the underlying Minecraft view.
@MainActor
public final class BeModOverlayView: UIView {
    public var onAction: ((BeModOverlayAction) -> Void)?

    /// Weak back-reference used by the installer to clear its host association
    /// even if another component detached this view before uninstalling it.
    weak var installedHostView: UIView?

    private var model = BeModOverlayModel()
    private var scale: BeModMenuScale
    private var settings: BeModSettings
    private var currentLayout: BeModOverlayLayout?

    private let modsButton = UIButton(type: .system)
    private let settingsButton = UIButton(type: .system)
    private let toggleButton = UIButton(type: .system)
    private var panelView: BeModMenuPanelView!

    public init(scale: BeModMenuScale? = nil, settingsStore: BeModSettingsStore = BeModSettingsStore()) {
        let loadedSettings = settingsStore.load()
        self.settings = loadedSettings
        self.scale = scale ?? loadedSettings.menuScale
        super.init(frame: .zero)
        configureButton(modsButton, title: "Mods", accessibilityLabel: "Open Mods")
        configureButton(settingsButton, title: "Settings", accessibilityLabel: "Open Settings")
        configureButton(toggleButton, title: "Be", accessibilityLabel: "Toggle BeMod menu")
        panelView = BeModMenuPanelView(store: settingsStore, onClose: { [weak self] in
            self?.closePanel()
        }, onSettingsChanged: { [weak self] settings in
            guard let self else { return }
            self.settings = settings
            self.scale = settings.menuScale
            self.toggleButton.isHidden = !settings.showMenuShortcut
            self.setNeedsLayout()
        })

        modsButton.addTarget(self, action: #selector(openMods), for: .touchUpInside)
        settingsButton.addTarget(self, action: #selector(openSettings), for: .touchUpInside)
        toggleButton.addTarget(self, action: #selector(toggleMenu), for: .touchUpInside)
        toggleButton.isHidden = !loadedSettings.showMenuShortcut

        addSubview(modsButton)
        addSubview(settingsButton)
        addSubview(toggleButton)
        panelView.isHidden = true
        addSubview(panelView)
        isOpaque = false
        backgroundColor = .clear
        accessibilityViewIsModal = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("BeModOverlayView does not support storyboard construction")
    }

    /// Only visible BeMod control regions are hit-testable. All other points
    /// return false so UIKit can deliver the touch to Minecraft underneath.
    public override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        if !panelView.isHidden && panelView.frame.contains(point) { return true }
        if !toggleButton.isHidden && toggleButton.frame.contains(point) { return true }
        if !modsButton.isHidden && modsButton.frame.contains(point) { return true }
        if !settingsButton.isHidden && settingsButton.frame.contains(point) { return true }
        return false
    }

    public override func layoutSubviews() {
        super.layoutSubviews()

        let layout = BeModOverlayLayout(
            viewport: bounds.size,
            safeInsets: BeModOverlayInsets(
                top: Double(safeAreaInsets.top),
                right: Double(safeAreaInsets.right),
                bottom: Double(safeAreaInsets.bottom),
                left: Double(safeAreaInsets.left)
            ),
            scale: scale,
            isExpanded: model.isExpanded
        )
        currentLayout = layout

        modsButton.frame = layout.modsFrame ?? .zero
        settingsButton.frame = layout.settingsFrame ?? .zero
        toggleButton.frame = layout.toggleFrame
        toggleButton.isHidden = !settings.showMenuShortcut
        let panelWidth = min(360, max(0, bounds.width - 32))
        let panelHeight = min(340, max(0, bounds.height - safeAreaInsets.top - safeAreaInsets.bottom - 40))
        panelView.frame = CGRect(
            x: (bounds.width - panelWidth) / 2,
            y: safeAreaInsets.top + max(12, (bounds.height - safeAreaInsets.top - safeAreaInsets.bottom - panelHeight) / 2),
            width: panelWidth,
            height: panelHeight
        )
        for button in [modsButton, settingsButton, toggleButton] {
            button.layer.cornerRadius = button.bounds.width / 2
        }
        modsButton.isHidden = layout.modsFrame == nil
        settingsButton.isHidden = layout.settingsFrame == nil
    }

    private func configureButton(
        _ button: UIButton,
        title: String,
        accessibilityLabel: String
    ) {
        button.setTitle(title, for: .normal)
        button.setTitleColor(.label, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 11, weight: .semibold)
        button.backgroundColor = UIColor.secondarySystemBackground.withAlphaComponent(0.86)
        button.layer.cornerRadius = 12
        button.layer.borderWidth = 0.5
        button.layer.borderColor = UIColor.separator.withAlphaComponent(0.45).cgColor
        button.clipsToBounds = true
        button.accessibilityLabel = accessibilityLabel
        button.accessibilityTraits = .button
    }

    @objc private func openMods() {
        activate(.mods)
    }

    @objc private func openSettings() {
        activate(.settings)
    }

    @objc private func toggleMenu() {
        activate(.toggleOverlay)
    }

    /// Closing a page returns the floating controls to their collapsed state.
    /// This keeps the close action consistent with the overlay's initial state.
    private func closePanel() {
        panelView.isHidden = true
        model = BeModOverlayModel(isExpanded: false)
        setNeedsLayout()
        layoutIfNeeded()
    }

    private func activate(_ action: BeModOverlayAction) {
        let page = model.activate(action)
        if let page {
            panelView.show(page: page)
            panelView.isHidden = false
            bringSubviewToFront(panelView)
        } else if action == .toggleOverlay && !model.isExpanded {
            panelView.isHidden = true
        }
        guard action == .toggleOverlay || page != nil else { return }
        setNeedsLayout()
        layoutIfNeeded()
        onAction?(action)
    }
}

#endif
