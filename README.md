# 윈도우 → 맥 메모장

[English](README.en.md) · [Windows 10 화면 비교](#windows-10-화면-비교)

한국어 Windows 10 메모장의 흰 편집창과 글자 모양을 좋아하는 Mac 사용자를 위한 일반 텍스트 편집기입니다. Swift와 AppKit으로 만들었습니다. Microsoft와 무관한 독립 프로젝트입니다.

![윈도우 → 맥 메모장 편집 화면](docs/preview.png)

## 설치와 실행

macOS 13 이상에서 Apple Silicon과 Intel을 지원합니다. Xcode 16 이상 또는 해당 Command Line Tools와 macOS 15 이상 SDK를 준비한 뒤 터미널에서 실행하세요. 별도 패키지는 필요 없습니다.

```sh
git clone https://github.com/cute-gorilla/windows-notepad-for-mac.git
cd windows-notepad-for-mac
make run
```

빌드된 `outputs/WindowsNotepadForMac.app`을 응용 프로그램 폴더로 옮기면 다음부터 바로 열 수 있습니다. 로컬 빌드는 임시 서명을 사용하며 Apple 공증을 받지 않았습니다.

- `make verify`로 앱 서명과 Info.plist를 검사하고 아키텍처를 출력합니다.
- `make test`로 한글 조합, 연속 삭제, 자동 줄 바꿈, 상태 표시, 인코딩과 줄 끝 변환을 검사합니다. 화면 예시는 `work/preview.png`와 `work/menu.png`로 생성됩니다.

## 언어 전환

처음 실행하면 Mac의 우선 언어가 한국어일 때 한국어로, 그 외에는 영어로 열립니다. 문서 창의 **보기 → 언어 변경 · English** 또는 **View → Language · 한국어**를 선택하면 열린 창에 즉시 적용됩니다. 다음 실행에도 설정이 유지됩니다. macOS가 제공하는 파일 선택창과 글꼴 패널은 시스템 언어를 따릅니다.

## 미저장 문서 복구

문서를 수정하면 약 1초 뒤에 이 Mac에 복구본을 만듭니다. 창이 포커스를 잃을 때도 대기 중인 변경 사항을 기록합니다. 앱이 갑자기 종료되면 다음 실행 때 각 문서가 **(복구됨)** 창에 열립니다. 마지막 복구본의 내용과 커서 위치, 인코딩, 줄 바꿈 형식을 복원합니다. 원본 파일은 그대로 두며 **저장**을 누르면 저장 위치를 다시 선택할 수 있습니다.

저장을 마치거나 변경 사항을 버리기로 확정하면 해당 복구본이 지워집니다. 종료를 취소하면 미저장 문서의 복구본을 유지합니다. 마지막 기록 이후에 입력한 글자는 유실될 수 있습니다.

복구본은 `~/Library/Application Support/WindowsNotepadForMac/Recovery/` 아래 사용자 전용 폴더에 암호화되지 않은 JSON 파일로 저장됩니다. 같은 계정으로 실행되는 다른 프로그램에서도 읽을 수 있습니다. 복구 처리 중 오류가 발생하면 경고를 표시하며, 손상된 복구본은 지우지 않습니다.

## 글꼴과 화면

설치된 맑은 고딕을 우선 사용합니다. 시스템에 등록되지 않았으면 로컬 Microsoft Office 앱 안의 malgun.ttf를 찾아 실행 중에만 등록합니다. 이 글꼴을 찾을 수 없으면 Apple SD 산돌고딕 Neo를 사용합니다. 글꼴 파일은 배포본에 포함하지 않습니다.

- **도움말 → 메모장 정보**에서 현재 사용 중인 글꼴을 확인합니다.
- **서식 → 글꼴**에서 글꼴을 바꾸고 **보기 → 기본 글꼴 복원**으로 되돌립니다.
- **보기 → 윈도우식 선명한 글자**를 끄면 macOS 기본 방식으로 표시합니다. 기본 설정은 가로로 세 배 확대해 그린 글자를 다시 줄여 옛 메모장의 획을 흉내 냅니다. Windows ClearType과 픽셀 단위로 다를 수 있습니다.

## 편집

| 동작 | 단축키 |
| --- | --- |
| 새 문서, 열기, 저장 | ⌘ 또는 Ctrl + N, O, S |
| 새 창, 다른 이름으로 저장 | ⌘ 또는 Ctrl + Shift + N, S |
| 찾기, 바꾸기 | ⌘F 또는 Ctrl+F, Ctrl+H |
| 다음 찾기, 줄 이동 | ⌘G, Ctrl+G |
| 확대, 축소, 100% | Ctrl+=, Ctrl+-, Ctrl+0 |
| 시간과 날짜 삽입 | F5 |
| 파일, 편집, 서식, 보기, 도움말 메뉴 | Option + F, E, O, V, H |

새 문서는 UTF-8과 Windows 줄 끝(CRLF)을 사용합니다. 상태 표시줄에서 인코딩과 줄 끝을 클릭해 바꿀 수 있습니다. UTF-8, UTF-8 BOM, UTF-16 LE/BE(BOM 포함), CP949와 CRLF, LF, CR을 지원합니다. 열기 제한은 32 MiB입니다. 원본 파일은 직접 저장할 때만 변경됩니다. 디스크에서 바뀐 파일이나 여러 줄 끝 형식이 섞인 파일을 저장하기 전에 확인합니다.

## Windows 10 화면 비교

[CodeOmni의 Windows 10 메모장 원본](https://codeomni.tistory.com/268) · [윈도우 → 맥 메모장 캡처](docs/comparison.png)

양쪽 모두 빈 문서에 **가나다**를 입력하고 100%에서 서식 메뉴를 열었습니다. 상태 표시줄은 1행 4열, Windows (CRLF), UTF-8입니다. 원본에는 녹색 제목 표시줄과 글꼴 항목을 강조한 테두리가 보입니다. 이 앱은 흰색 제목 표시줄을 사용합니다. 원본의 화면 배율과 글꼴 설정이 확인되지 않아 픽셀 단위로 동일한지는 판단할 수 없습니다.

![서식 메뉴와 가나다 비교용 화면](docs/comparison.png)

## 수정과 검증

`Sources/Editor.swift`에서 텍스트 입력과 커서를, `Sources/Ink.swift`에서 글자 표시를, `Sources/Chrome.swift`와 `Sources/Menus.swift`에서 창과 메뉴를 관리합니다. 파일 처리는 `Sources/Document.swift`에 있습니다.

복구 로직은 `Sources/Recovery.swift`, 언어 설정은 `Sources/Language.swift`에 있습니다. `make test`는 별도 시험 폴더에서 예시 문서 두 개를 편집한 테스트 프로세스만 강제 종료하고 복구 결과를 검사합니다. 언어별 메뉴와 비교용 화면도 `work/`에 생성합니다.

커서 잔상 재현 방법은 다음과 같습니다. `한글 테스트 abc`를 붙여넣고 왼쪽 두 번, 오른쪽 한 번, ⌘→를 누른 다음 백스페이스를 두 번 누릅니다. 마지막 a 뒤의 커서가 깜박일 때 삭제한 b와 c 자리에는 세로선이 없어야 합니다.

## 라이선스

코드와 직접 그린 아이콘은 [MIT 라이선스](LICENSE)로 배포합니다. Windows와 Microsoft는 각 소유자의 상표입니다.
