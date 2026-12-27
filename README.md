# alma-releases

이 저장소는 [kargnas/alma](https://github.com/kargnas/alma)의 `fork` 브랜치를 맥(Apple Silicon)과 윈도우(x64) 앱으로 빌드해서 [Releases](https://github.com/kargnas/alma-releases/releases)에 올립니다. kargnas/alma는 [yetone/alma](https://github.com/yetone/alma)의 개인 포크입니다. 포크로 빌드한 앱은 이 저장소의 릴리스에서만 업데이트를 받습니다.

## 설치

[최신 릴리스](https://github.com/kargnas/alma-releases/releases/latest)에서 받습니다.

- macOS (Apple Silicon): `alma-<버전>-mac-arm64.dmg`
- Windows (x64): `alma-<버전>-win-x64.exe`

Windows 설치 파일은 서명하지 않습니다. Windows가 실행을 막으면 "추가 정보"를 누른 뒤 "실행"을 누르세요. macOS 앱은 Developer ID로 서명하고 공증합니다.

설치한 앱은 스스로 업데이트합니다. 업데이트 주소가 없는 예전 포크 빌드는 스스로 업데이트하지 못하므로, 이 저장소의 릴리스로 한 번 직접 바꿔야 합니다.

## 버전 번호

릴리스 태그는 `v<원본 버전>.<n>` 형식입니다. 원본 버전은 그 커밋의 `package.json` 버전, 곧 포크가 바탕으로 삼은 yetone/alma의 릴리스입니다. n은 같은 원본 버전으로 만든 릴리스의 순번이며 1부터 시작합니다.

앱은 버전을 숫자 단위로 비교합니다(kargnas/alma `desktop-native/internal/nupdate/feed.go`의 `Compare`). 그래서 번호는 항상 올라갑니다.

- `0.4.3098.2`는 `0.4.3098.1`보다 높고, 같은 원본 버전의 로컬 빌드 `0.4.3098`보다도 높습니다.
- 원본을 합쳐 원본 버전이 오르면 n은 1부터 다시 시작합니다. `0.4.3140.1`은 `0.4.3098.9`보다 높습니다.

`-ko.1` 같은 접미사는 쓰지 않습니다. 앱이 그 부분을 사전 릴리스로 읽어서 `0.4.3098-ko.1`을 `0.4.3098`보다 낮게 비교하기 때문입니다.

n은 이 저장소의 `v*` 태그로 셉니다. 게시한 릴리스를 지워도 태그는 남으므로, 그 번호를 이미 설치한 앱이 있는 상태에서 같은 번호가 다른 내용으로 다시 나오지 않습니다. 그래서 릴리스를 지우더라도 태그는 지우지 마세요. 계산한 번호가 가장 높은 태그보다 높지 않으면 워크플로가 실패합니다.

## 업데이트

포크의 almapack은 앱의 `app-update.yml`에 `https://github.com/kargnas/alma-releases/releases/latest/download/`를 넣습니다. 앱은 이 주소 아래의 `latest-mac.yml`(맥)이나 `latest.yml`(윈도우)을 읽고, 거기 적힌 파일을 같은 주소에서 받습니다. GitHub는 이 주소를 가장 최근 릴리스로 보냅니다. 빌드 워크플로는 앱의 업데이트 주소가 이 주소와 다르면 실패합니다.

앱은 업데이트를 이렇게 확인합니다.

- 피드에 `product: alma-native`가 있어야 하고, https 주소만 받습니다.
- 받은 파일의 크기와 sha512가 피드와 같아야 합니다.
- 맥: 새 앱의 번들 ID와 버전이 맞아야 하고, 설치된 앱이 서명돼 있으면 새 앱도 같은 팀(`TeamIdentifier`)으로 서명돼 있어야 합니다.
- 윈도우: 설치 파일이 PE 파일이어야 하고, 설치된 앱이 Authenticode로 서명돼 있을 때만 같은 서명자인지 봅니다. 이 저장소의 윈도우 앱은 서명하지 않으므로 이 확인은 하지 않습니다.

업데이트 창의 릴리스 노트는 먼저 각 릴리스에 붙는 `release-notes.json`에서 읽습니다. 이 파일을 읽지 못하면 앱은 원본(yetone/alma-releases)의 노트로 대신합니다.

## 릴리스가 만들어지는 과정

`.github/workflows/release.yml`이 한 번에 하나씩 돕니다.

1. 예약 실행이 30분마다(UTC 기준 매시 17분과 47분) kargnas/alma `fork`의 마지막 커밋을 봅니다. 가장 높은 릴리스의 노트가 링크한 커밋과 같으면 바로 끝납니다. 원본을 합친 머지도 다른 머지와 똑같이 릴리스됩니다.
2. 맥과 윈도우를 각자의 러너에서 빌드합니다(`.github/workflows/build.yml`). 빌드마다 앱의 `--self-test`, 피드 검증(`almapack -verify`), 업데이트 주소와 버전 확인을 거칩니다. 맥은 서명과 공증도 확인합니다.
3. 두 빌드가 모두 성공하면 초안 릴리스에 파일을 올리고, 모든 파일이 같은 크기로 올라갔는지 확인한 뒤 공개하고 Latest로 표시합니다. 마지막으로 `releases/latest` 주소의 피드가 새 버전을 가리키는지 확인합니다.

하나라도 실패하면 아무것도 공개하지 않으므로, 다음 예약 실행이 같은 커밋을 다시 빌드합니다. 남은 초안은 다음 실행이 지웁니다.

직접 실행하려면 Actions → Release → Run workflow에서 `ref`(기본값 `fork`)를 고릅니다. `publish`를 끄면 서명 시크릿이 없어도 빌드하고, 초안까지 올린 뒤 지웁니다.

GitHub는 공개 저장소에 60일 동안 활동이 없으면 예약 워크플로를 끕니다. 그때는 Actions 탭에서 Release 워크플로를 다시 켜세요.

## 시크릿

맥 앱은 Developer ID로 서명하고 공증해야만 게시합니다. 아래 시크릿이 없으면 예약 실행은 경고만 남기고 빌드하지 않습니다.

| 시크릿 | 용도 |
| --- | --- |
| `MAC_CERTIFICATE_P12` | Developer ID Application 인증서와 개인 키(.p12)의 base64 |
| `MAC_CERTIFICATE_PASSWORD` | 위 .p12의 비밀번호 |
| `APPLE_API_KEY_P8`, `APPLE_API_KEY_ID`, `APPLE_API_ISSUER` | 공증에 쓰는 App Store Connect API 키(.p8의 내용), 키 ID, Issuer ID |
| `APPLE_ID`, `APPLE_APP_SPECIFIC_PASSWORD`, `APPLE_TEAM_ID` | API 키 대신 쓸 수 있는 Apple ID |

kargnas/magpie-releases와 이름이 같으므로 같은 값을 넣으면 됩니다. 인증서는 지금 설치된 앱과 같은 팀이어야 합니다. 팀이 다르면 설치된 앱이 업데이트를 거절합니다. `GITHUB_TOKEN`은 GitHub가 자동으로 줍니다.

### 인증서 바꾸기

`.github/workflows/certificate.yml`이 매주 월요일에 `MAC_CERTIFICATE_P12`의 만료일을 봅니다. 30일 안에 끝나면 일부러 실패합니다. GitHub는 예약 실행이 실패해야 알림을 보내기 때문입니다. 지금 인증서의 만료일은 이 워크플로의 로그에 나옵니다. Release 워크플로도 빌드하기 전에 인증서가 끝났거나 다른 팀의 것이면 실패합니다.

인증서가 끝나도 이미 나온 릴리스는 그대로 설치되고 실행됩니다. 앱에 서명할 때 타임스탬프를 받고 공증하기 때문입니다([Apple의 안내](https://developer.apple.com/news/?id=w4atic4c)). 새 릴리스만 만들지 못합니다. 같은 팀의 새 인증서로 바꾸면 설치된 앱은 업데이트를 계속 받습니다. 앱은 인증서가 아니라 팀을 비교하고, macOS가 앱을 알아보는 조건에도 팀만 들어 있습니다.

1. [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources)에서 같은 팀으로 **Developer ID Application** 인증서를 새로 만듭니다. Account Holder만 만들 수 있습니다. 중간 인증서를 고르라고 하면 **G2 Sub-CA**를 고릅니다. 이전 Sub-CA는 2027-02-01에 끝나므로, 그것으로 만든 인증서도 그날 끝납니다. G2 인증서는 1년마다 다시 만들어야 합니다.
2. 키체인 접근에서 새 인증서와 개인 키만 .p12로 내보냅니다. 이전 인증서와 이름이 같으므로 만료일을 보고 고릅니다.
3. 시크릿 두 개를 바꿉니다. 공증 키는 그대로 둡니다.

   ```sh
   base64 -i DeveloperID.p12 | gh secret set MAC_CERTIFICATE_P12 -R kargnas/alma-releases
   gh secret set MAC_CERTIFICATE_PASSWORD -R kargnas/alma-releases
   ```

4. Actions → Certificate → Run workflow가 성공하고 로그에 새 만료일이 나오는지 봅니다.

이전 인증서를 폐기(revoke)하지 마세요. 폐기하면 그 인증서로 서명한 릴리스를 새로 설치할 수 없습니다. 만료되게 두면 됩니다.

## 업데이트 시험

`.github/workflows/update-e2e.yml`은 릴리스와 같은 방식으로 빌드한 앱을 맥과 윈도우 러너의 임시 폴더에 설치하고, 앱이 높은 버전을 찾아 받아서 스스로 바뀌는지 확인합니다. 앱의 데이터도 임시 폴더에 둡니다.

- `from`을 비우면 `ref`를 `<원본 버전>.0`과 다음 릴리스 번호로 두 번 빌드하고, 두 번째 빌드를 러너 안(127.0.0.1)에서 내려 줍니다. 아무것도 게시하지 않습니다.
- `from`에 게시된 릴리스(예: `0.4.3098.1`)를 넣으면 그 릴리스를 설치하고 실제 주소(`releases/latest`)에서 업데이트합니다.

## 스크립트와 테스트

- `scripts/version.sh`: 릴리스 번호, 가장 높은 릴리스, 그 릴리스를 만든 커밋
- `scripts/notes.sh`: 릴리스 본문, 피드에 넣을 바뀐 내용, `release-notes.json`
- `scripts/update-e2e-mac.sh`, `scripts/update-e2e-win.ps1`: 업데이트 시험
- `scripts/certificate.sh`: 서명 인증서의 종류, 팀, 만료일

`scripts/version-test.sh`는 가짜 `gh`와 로컬 git 저장소로 `version.sh`와 `notes.sh`를 확인합니다. 네트워크에 접속하지 않습니다.
`scripts/certificate-test.sh`는 임시로 만든 인증서로 `certificate.sh`를 확인합니다. OpenSSL 3이 필요합니다.
