# 큐플로우 (CueFlow) 공식 데스크톱 설치 & 자동 업데이트 채널

방송·강연 현장을 위한 초저지연 한국어 음성추적(`HyperTrack v5` · macOS 네이티브 `Speech.framework`), 리더 컴포트 광학 엔진 및 다중 HDMI TV 스마트 프롬프터 **CueFlow**의 공식 배포 채널입니다.

---

## 1. macOS 설치 (Apple Silicon M1~M4 & 구형 Intel 공용 · macOS 12~27 지원)

> **권장 (15초 원클릭 설치)**: 웹 브라우저 다운로드 시 발생하는 macOS 보안 격리(`com.apple.quarantine` 및 macOS 26/27 `_dyld_start` 대기 현상)를 원천 차단하고, 현재 맥북의 CPU(`arm64` / `x86_64`)를 자동 감지해 설치 후 즉시 실행합니다.

1. 맥북에서 **`Command(⌘) + Space`**를 눌러 **`터미널`**(`Terminal`)을 엽니다.
2. 아래 **1줄 명령어**를 그대로 복사해 붙여넣고 **엔터(Return)**를 누릅니다.

```zsh
curl -fsSL https://raw.githubusercontent.com/Duk-97/cueflow-releases/main/install-mac.sh | zsh
```

3. 설치가 완료되면 **`~/Applications/CueFlow.app`**에 앱이 설치되고 자동으로 실행됩니다.
   - 열린 **CueFlow** Dock 아이콘을 **우클릭 → `옵션 → Dock에 유지`**로 고정해 두거나, Spotlight(`⌘ + Space` → `CueFlow`)로 언제든 실행할 수 있습니다.
   - 최초 실행 시 **마이크** 및 **음성 인식** 권한을 허용해 주세요.

---

## 2. Windows (64-bit) 설치

우측 **[Releases](https://github.com/Duk-97/cueflow-releases/releases/latest)** 페이지에서 **`CueFlow-*-Windows-Setup.exe`** 파일을 다운로드해 실행합니다.

---

## 3. 인앱 원클릭 자동 업데이트 (최초 1회 설치 이후)

- 한 번 설치된 모든 맥북·윈도우 PC에서는 새 버전 출시 시 상단 툴바의 **설정(`⚙️`)** 버튼에 초록색 업데이트 배지가 자동 점등됩니다.
- 터미널이나 브라우저 다운로드 없이 **[설정 `⚙️` → 소프트웨어 업데이트 → 지금 업데이트 설치]** 버튼 클릭 한 번으로 SHA-256 무결성 검증 및 원고 자동 백업 후 즉시 업데이트됩니다.
