import CoreFoundation
import Foundation

enum LineEnding: String, CaseIterable, Codable {
  case windows = "Windows (CRLF)"
  case unix = "Unix (LF)"
  case mac = "Mac (CR)"
  var sequence: String {
    switch self {
    case .windows: return "\r\n"
    case .unix: return "\n"
    case .mac: return "\r"
    }
  }
}

enum CharacterSetID: String, CaseIterable, Codable {
  case utf8 = "UTF-8"
  case signature = "UTF-8 BOM"
  case le = "UTF-16 LE"
  case be = "UTF-16 BE"
  case korean = "CP949"
  var encoding: String.Encoding {
    switch self {
    case .le: return .utf16LittleEndian
    case .be: return .utf16BigEndian
    case .korean:
      return String.Encoding(
        rawValue: CFStringConvertEncodingToNSStringEncoding(
          CFStringConvertWindowsCodepageToEncoding(949)))
    default: return .utf8
    }
  }
  var prefix: Data {
    switch self {
    case .signature: return Data([0xef, 0xbb, 0xbf])
    case .le: return Data([0xff, 0xfe])
    case .be: return Data([0xfe, 0xff])
    default: return Data()
    }
  }
}

enum NoteError: LocalizedError {
  case unreadable, loss, oversized
  var errorDescription: String? {
    switch self {
    case .unreadable:
      return tr(
        "읽을 수 없는 텍스트 형식입니다. 원본 파일은 변경되지 않았습니다.",
        "Unsupported text format. The original file is unchanged.")
    case .loss:
      return tr(
        "현재 인코딩으로 저장할 수 없는 문자가 있습니다. 인코딩을 UTF-8로 변경하세요.",
        "Some characters cannot be saved in this encoding. Switch to UTF-8.")
    case .oversized:
      return tr("이 버전은 32MB 이하의 텍스트 파일을 지원합니다.", "This version opens text files up to 32 MiB.")
    }
  }
}

struct Document {
  var url: URL?
  var contents = ""
  var encoding = CharacterSetID.utf8
  var ending = LineEnding.windows
  var original: Data?
  var mixed = false
  static func normalized(_ s: String) -> String {
    s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
  }
  static func read(_ url: URL) throws -> Document {
    if try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0 > 32 * 1024 * 1024 {
      throw NoteError.oversized
    }
    return try decode(Data(contentsOf: url), url: url)
  }
  static func decode(_ data: Data, url: URL? = nil) throws -> Document {
    let bom = [CharacterSetID.signature, .le, .be].first { data.starts(with: $0.prefix) }
    let choices: [CharacterSetID] = bom.map { [$0] } ?? [.utf8, .korean]
    for code in choices {
      let payload = data.dropFirst(code.prefix.count)
      guard let raw = String(data: payload, encoding: code.encoding), !raw.utf8.contains(0),
        raw.data(using: code.encoding) == payload
      else { continue }
      let crlf = raw.contains("\r\n")
      let other = raw.replacingOccurrences(of: "\r\n", with: "")
      let endings = [crlf, other.contains("\n"), other.contains("\r")].filter { $0 }.count
      let style: LineEnding =
        crlf ? .windows : other.contains("\n") ? .unix : other.contains("\r") ? .mac : .windows
      return Document(
        url: url, contents: normalized(raw), encoding: code, ending: style, original: data,
        mixed: endings > 1)
    }
    throw NoteError.unreadable
  }
  func encoded(_ string: String) throws -> Data {
    let raw = Self.normalized(string).replacingOccurrences(of: "\n", with: ending.sequence)
    guard let bytes = raw.data(using: encoding.encoding, allowLossyConversion: false),
      let decoded = String(data: bytes, encoding: encoding.encoding),
      decoded.utf8.elementsEqual(raw.utf8)
    else { throw NoteError.loss }
    return encoding.prefix + bytes
  }
  func diskChanged() -> Bool {
    guard let file = url, let baseline = original else { return false }
    return (try? Data(contentsOf: file)) != baseline
  }
  mutating func write(_ value: String, to url: URL) throws {
    let data = try encoded(value)
    try data.write(to: url, options: .atomic)
    self.url = url
    original = data
    contents = value
    mixed = false
  }
}

func lineColumn(_ text: NSString, at index: Int) -> (Int, Int) {
  let offset = min(max(index, 0), text.length)
  let before = text.substring(to: offset)
  let line = 1 + before.utf8.reduce(0) { $1 == 10 ? $0 + 1 : $0 }
  let from = before.lastIndex(of: "\n").map { before.index(after: $0) } ?? before.startIndex
  return (line, 1 + before[from...].utf16.count)
}
