import AppKit
import Darwin

// A recovered note never inherits a writable URL from a previous session.
struct Draft: Codable {
  let text: String
  let name: String?
  let encoding: CharacterSetID
  let ending: LineEnding
  let mixed: Bool
  let caret: Int
}

final class RecoveryStore {
  private let directory: URL
  private let manager = FileManager.default
  private var lockFD: Int32 = -1
  private let permissions: [FileAttributeKey: Any] = [.posixPermissions: 0o700]

  static func standard() throws -> RecoveryStore {
    let base = try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask,
      appropriateFor: nil, create: true)
    return try RecoveryStore(
      root: base.appendingPathComponent("WindowsNotepadForMac/Recovery", isDirectory: true))
  }

  init(root: URL) throws {
    directory = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try manager.createDirectory(
      at: directory, withIntermediateDirectories: true, attributes: permissions)
    lockFD = try Self.lock(directory)
    var local = directory
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? local.setResourceValues(values)
  }

  // macOS acquires the lock when opening the folder and releases it even on SIGKILL.
  private static func lock(_ dir: URL) throws -> Int32 {
    let fd = Darwin.open(
      dir.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_EXLOCK | O_NONBLOCK | O_CLOEXEC)
    if fd < 0 { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    return fd
  }
  deinit {
    if lockFD >= 0 {
      _ = Darwin.rmdir(directory.path)  // succeeds only when empty
      Darwin.close(lockFD)
    }
  }

  private func file(_ id: UUID) -> URL {
    directory.appendingPathComponent(id.uuidString).appendingPathExtension("json")
  }
  func write(_ draft: Draft, id: UUID) throws {
    try JSONEncoder().encode(draft).write(to: file(id), options: .atomic)
  }
  func remove(_ id: UUID) throws {
    if Darwin.unlink(file(id).path) != 0 && errno != ENOENT {
      throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }
  }

  // Claim each file by moving it within the same filesystem. Preserve damaged copies.
  func recover(_ accept: (UUID, Draft) -> Void) throws -> Int {
    var failures = 0
    let root = directory.deletingLastPathComponent()
    for old in try manager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
    where old.lastPathComponent != directory.lastPathComponent
      && UUID(uuidString: old.lastPathComponent) != nil
    {
      let fd: Int32
      do { fd = try Self.lock(old) } catch let error as POSIXError
        where error.code == .EAGAIN || error.code == .ENOENT
      { continue } catch {
        failures += 1
        continue
      }
      defer { Darwin.close(fd) }
      for url in try manager.contentsOfDirectory(
        at: old, includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey])
      where url.pathExtension == "json" {
        do {
          let info = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
          guard info.isRegularFile == true, info.isSymbolicLink != true else {
            failures += 1
            continue
          }
          let draft = try JSONDecoder().decode(Draft.self, from: Data(contentsOf: url))
          let id = UUID()
          try manager.moveItem(at: url, to: file(id))
          accept(id, draft)
        } catch { failures += 1 }
      }
      _ = Darwin.rmdir(old.path)
    }
    return failures
  }
}

extension PadApp {
  func startRecovery() {
    do {
      let store = try RecoveryStore.standard()
      recovery = store
      let errors = try store.recover { id, draft in
        self.addWindow(recovered: (id, draft))
      }
      if errors > 0 { warnRecovery() }
    } catch { warnRecovery() }
  }
  func warnRecovery() {
    guard !warned else { return }
    warned = true
    DispatchQueue.main.async {
      let a = NSAlert()
      a.messageText = tr("복구본 처리 오류", "Recovery problem")
      a.informativeText = tr(
        "일부 복구본을 읽거나 저장하거나 지울 수 없습니다. 작업 중인 문서를 직접 저장하세요.",
        "Some drafts could not be read, saved or removed. Save your work manually.")
      a.addButton(withTitle: tr("확인", "OK"))
      a.runModal()
    }
  }
}

extension Editor {
  func scheduleDraft() {
    guard app?.recovery != nil, !updating, dirty, draftTimer == nil else { return }
    // A fixed interval from the first change prevents continuous typing from starving writes.
    draftTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: false) { [weak self] _ in
      self?.flushDraft()
    }
  }
  func flushDraft() {
    draftTimer?.invalidate()
    draftTimer = nil
    guard let store = app?.recovery, dirty, !updating else { return }
    // Save the visible string even during a long sequence of IME compositions.
    // Reading it does not commit the user's ongoing input.
    let snapshot = Draft(
      text: editor.string, name: doc.url?.lastPathComponent ?? recoveredName,
      encoding: doc.encoding, ending: doc.ending, mixed: doc.mixed,
      caret: editor.selectedRange().location)
    do { try store.write(snapshot, id: draftID) } catch { app?.warnRecovery() }
  }
  func clearDraft() {
    draftTimer?.invalidate()
    draftTimer = nil
    do { try app?.recovery?.remove(draftID) } catch { app?.warnRecovery() }
    draftID = UUID()
    recoveredName = nil
    recovered = false
  }
  func restore(_ id: UUID, _ draft: Draft) {
    loadNote(
      Document(
        contents: draft.text, encoding: draft.encoding, ending: draft.ending, mixed: draft.mixed))
    draftID = id
    recoveredName = draft.name
    recovered = true
    dirty = true
    let caret = NSRange(location: max(0, min(storage.length, draft.caret)), length: 0)
    editor.setSelectedRange(caret)
    editor.scrollRangeToVisible(caret)
    updateStatus()
  }
}
