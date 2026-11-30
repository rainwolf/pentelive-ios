import UIKit

/// Editor for a private turn-based game note. Never logs note text.
final class TbNoteViewController: UIViewController, UITextViewDelegate, UIAdaptivePresentationControllerDelegate {
    let textView = UITextView()
    let statusLabel = UILabel()
    let counterLabel = UILabel()
    let conflictView = UIView()
    let conflictTextView = UITextView()
    let renewButton = UIButton(type: .system)
    private(set) var saveItem: UIBarButtonItem?
    private(set) var mode: TbNoteMode
    private(set) var serverUpdated: Int64?

    private let gid: String
    private let saveAction: (String, String, Int64?, @escaping (TbNoteReply) -> Void) -> Void
    private var savedText: String
    /// Called with the stored note text after a save or a conflict reload.
    var onNoteChanged: ((String) -> Void)?
    private var saving = false
    private let hintLabel = UILabel()
    let placeholderLabel = UILabel()

    var isDirty: Bool {
        textView.text != savedText
    }

    init(gid: String,
         note: TbNote,
         mode: TbNoteMode,
         save: @escaping (String, String, Int64?, @escaping (TbNoteReply) -> Void) -> Void = TbNoteService.save)
    {
        self.gid = gid
        self.mode = mode == .subscribeOnly ? .readOnly : mode
        savedText = note.note
        serverUpdated = note.updated
        saveAction = save
        super.init(nibName: nil, bundle: nil)
        title = NSLocalizedString("Private notes", comment: "TB notes editor title")
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - Presentation

    static func present(from presenter: UIViewController, gid: String, note: TbNote, mode: TbNoteMode,
                        onNoteChanged: ((String) -> Void)? = nil)
    {
        let editor = TbNoteViewController(gid: gid, note: note, mode: mode)
        editor.onNoteChanged = onNoteChanged
        let nav = UINavigationController(rootViewController: editor)
        nav.modalPresentationStyle = .formSheet
        nav.presentationController?.delegate = editor
        presenter.present(nav, animated: true)
    }

    // MARK: - Layout

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        hintLabel.text = NSLocalizedString("Only you can see this note. Use it for your plan or ideas for later moves.", comment: "TB notes hint")
        hintLabel.font = .preferredFont(forTextStyle: .footnote)
        hintLabel.textColor = .secondaryLabel
        hintLabel.adjustsFontForContentSizeCategory = true
        hintLabel.numberOfLines = 0

        buildConflictView()

        textView.font = .preferredFont(forTextStyle: .body)
        textView.adjustsFontForContentSizeCategory = true
        textView.backgroundColor = .secondarySystemBackground
        textView.layer.cornerRadius = 8
        textView.textContainerInset = UIEdgeInsets(top: 8, left: 4, bottom: 8, right: 4)
        textView.text = savedText
        textView.delegate = self
        placeholderLabel.text = NSLocalizedString("Write your plan or ideas for later moves...", comment: "TB notes placeholder")
        placeholderLabel.font = .preferredFont(forTextStyle: .body)
        placeholderLabel.adjustsFontForContentSizeCategory = true
        placeholderLabel.textColor = .placeholderText
        placeholderLabel.numberOfLines = 0
        placeholderLabel.isAccessibilityElement = false
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        textView.addSubview(placeholderLabel)
        NSLayoutConstraint.activate([
            placeholderLabel.topAnchor.constraint(equalTo: textView.topAnchor, constant: 8),
            placeholderLabel.leadingAnchor.constraint(equalTo: textView.leadingAnchor, constant: 9),
            placeholderLabel.widthAnchor.constraint(equalTo: textView.widthAnchor, constant: -18),
        ])
        textView.setContentHuggingPriority(.defaultLow, for: .vertical)

        statusLabel.font = .preferredFont(forTextStyle: .footnote)
        statusLabel.textColor = .secondaryLabel
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.numberOfLines = 0
        counterLabel.font = .preferredFont(forTextStyle: .footnote)
        counterLabel.textColor = .secondaryLabel
        counterLabel.adjustsFontForContentSizeCategory = true
        counterLabel.textAlignment = .right
        counterLabel.setContentHuggingPriority(.required, for: .horizontal)
        counterLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        let footer = UIStackView(arrangedSubviews: [statusLabel, counterLabel])
        footer.axis = .horizontal
        footer.spacing = 8

        renewButton.setTitle(NSLocalizedString("Renew to edit", comment: "TB notes renew"), for: .normal)
        renewButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        renewButton.titleLabel?.adjustsFontForContentSizeCategory = true
        renewButton.addTarget(self, action: #selector(renewTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [hintLabel, conflictView, textView, footer, renewButton])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.layoutMarginsGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -8),
        ])

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: NSLocalizedString("Close", comment: ""), style: .plain, target: self, action: #selector(closeTapped)
        )
        conflictView.isHidden = true
        refresh()
    }

    private func buildConflictView() {
        let message = UILabel()
        message.text = NSLocalizedString("This note was changed on another device", comment: "TB notes conflict")
        message.font = .preferredFont(forTextStyle: .subheadline)
        message.adjustsFontForContentSizeCategory = true
        message.numberOfLines = 0
        conflictTextView.isEditable = false
        conflictTextView.font = .preferredFont(forTextStyle: .body)
        conflictTextView.adjustsFontForContentSizeCategory = true
        conflictTextView.backgroundColor = .tertiarySystemBackground
        conflictTextView.layer.cornerRadius = 8
        conflictTextView.heightAnchor.constraint(lessThanOrEqualToConstant: 120).isActive = true
        let heightHint = conflictTextView.heightAnchor.constraint(equalToConstant: 120)
        heightHint.priority = .defaultLow
        heightHint.isActive = true
        let use = UIButton(type: .system)
        use.setTitle(NSLocalizedString("Use this version", comment: "TB notes conflict"), for: .normal)
        use.addTarget(self, action: #selector(useServerVersionTapped), for: .touchUpInside)
        use.contentHorizontalAlignment = .leading
        let inner = UIStackView(arrangedSubviews: [message, conflictTextView, use])
        inner.axis = .vertical
        inner.spacing = 4
        inner.translatesAutoresizingMaskIntoConstraints = false
        conflictView.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.topAnchor.constraint(equalTo: conflictView.topAnchor),
            inner.bottomAnchor.constraint(equalTo: conflictView.bottomAnchor),
            inner.leadingAnchor.constraint(equalTo: conflictView.leadingAnchor),
            inner.trailingAnchor.constraint(equalTo: conflictView.trailingAnchor),
        ])
    }

    // MARK: - State

    private func refresh() {
        let editing = mode == .edit
        textView.isEditable = editing
        textView.isSelectable = true
        renewButton.isHidden = editing
        if editing {
            if saveItem == nil {
                saveItem = UIBarButtonItem(
                    title: NSLocalizedString("Save", comment: ""), style: .done, target: self, action: #selector(saveTapped)
                )
            }
            navigationItem.rightBarButtonItem = saveItem
        } else {
            navigationItem.rightBarButtonItem = nil
        }
        let text = textView.text ?? ""
        placeholderLabel.isHidden = !text.isEmpty
        saveItem?.isEnabled = editing && isDirty && !TbNotes.isTooLong(text) && !saving
        counterLabel.text = "\(TbNotes.length(text)) / \(TbNotes.maxLength)"
        counterLabel.textColor = TbNotes.isTooLong(text) ? .systemRed : .secondaryLabel
        let block = isDirty
        isModalInPresentation = block
        navigationController?.isModalInPresentation = block
    }

    func textViewDidChange(_: UITextView) {
        if statusLabel.text == NSLocalizedString("Saved", comment: "") {
            statusLabel.text = nil
        }
        refresh()
    }

    // MARK: - Actions

    @objc func saveTapped() {
        guard mode == .edit, !saving, isDirty, !TbNotes.isTooLong(textView.text) else { return }
        saving = true
        statusLabel.text = nil
        refresh()
        saveAction(gid, textView.text, serverUpdated) { [weak self] reply in
            self?.apply(reply)
        }
    }

    private func apply(_ reply: TbNoteReply) {
        saving = false
        switch reply {
        case let .note(note):
            savedText = note.note
            serverUpdated = note.updated
            statusLabel.text = NSLocalizedString("Saved", comment: "")
            onNoteChanged?(note.note)
        case let .conflict(note):
            serverUpdated = note.updated
            savedText = note.note
            conflictTextView.text = note.note
            onNoteChanged?(note.note)
            conflictView.isHidden = false
            mode = note.canEdit ? .edit : .readOnly
            statusLabel.text = NSLocalizedString("This note was changed on another device", comment: "TB notes conflict")
        case .error("subscribers_only"):
            mode = .readOnly
            statusLabel.text = NSLocalizedString("Private notes are for subscribers.", comment: "TB notes lapsed")
        case .error("too_long"):
            statusLabel.text = NSLocalizedString("Notes can be at most 2000 characters.", comment: "TB notes too long")
        case .error, .invalid:
            statusLabel.text = NSLocalizedString("Could not save note. Please try again.", comment: "TB notes save failure")
        }
        refresh()
    }

    @objc func useServerVersionTapped() {
        textView.text = conflictTextView.text
        conflictView.isHidden = true
        statusLabel.text = nil
        refresh()
    }

    @objc private func renewTapped() {
        StoreViewController.present(from: self)
    }

    @objc func closeTapped() {
        guard isDirty else {
            dismiss(animated: true)
            return
        }
        let sheet = UIAlertController(
            title: NSLocalizedString("Discard unsaved changes?", comment: ""), message: nil, preferredStyle: .actionSheet
        )
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Discard", comment: ""), style: .destructive) { [weak self] _ in
            self?.dismiss(animated: true)
        })
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Keep editing", comment: ""), style: .cancel))
        sheet.popoverPresentationController?.barButtonItem = navigationItem.leftBarButtonItem
        present(sheet, animated: true)
    }

    // MARK: - UIAdaptivePresentationControllerDelegate

    func presentationControllerShouldDismiss(_: UIPresentationController) -> Bool {
        !isDirty
    }

    func presentationControllerDidAttemptToDismiss(_: UIPresentationController) {
        closeTapped()
    }
}
