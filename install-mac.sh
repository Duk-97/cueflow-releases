#!/bin/sh
# ==============================================================================
# 큐플로우 (CueFlow) macOS 원클릭 자동 설치기 (Apple Silicon M1~M4 + Intel 공용)
#
# 사용법 (터미널에 아래 한 줄 붙여넣기 후 엔터):
#   curl -fsSL https://raw.githubusercontent.com/Duk-97/cueflow-releases/main/install-mac.sh | zsh
#
# 특징:
# - 브라우저 격리 속성(com.apple.quarantine / provenance) 원천 차단 (macOS 26/27 _dyld_start 멈춤 완벽 방지)
# - Apple Silicon(arm64) / 구형 Intel(x86_64) CPU 자동 감지 (Rosetta 쉘에서도 실제 물리 CPU 판별)
# - SHA-256 무결성 해시 검증
# - 비개발자 맥북에서도 Xcode Command Line Tools 설치 팝업 없이 즉시 설치
# - 개발 도구가 있는 맥북에서는 로컬 고유 CDHash 전체 재서명으로 기존 syspolicyd 캐시 오염까지 자동 치유
# - 설치 후 다음 버전부터는 앱 내부 [설정 ⚙️ → 소프트웨어 업데이트]에서 클릭 1번으로 자동 업데이트
# ==============================================================================
set -eu

REPO="${CUEFLOW_RELEASE_REPO:-Duk-97/cueflow-releases}"
INSTALL_DIR="${CUEFLOW_INSTALL_DIR:-$HOME/Applications}"
DEST_APP="${INSTALL_DIR%/}/CueFlow.app"

printf '\n🎬 큐플로우(CueFlow) macOS 자동 설치를 시작합니다...\n'

if [ "$(/usr/bin/uname -s)" != "Darwin" ]; then
  printf '❌ 오류: 이 설치 스크립트는 macOS 전용입니다.\n' >&2
  exit 1
fi

if [ "$(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null || printf '0')" = "1" ]; then
  ARCH="arm64"
  ARCH_LABEL="Apple Silicon (M1~M4 arm64)"
else
  ARCH="x86_64"
  ARCH_LABEL="Intel Mac (x86_64)"
fi
MACOS_VER="$(/usr/bin/sw_vers -productVersion 2>/dev/null || printf 'macOS')"
printf '   • 감지된 환경: macOS %s / %s\n' "$MACOS_VER" "$ARCH_LABEL"

if [ -n "${CUEFLOW_VERSION:-}" ]; then
  TAG_CLEAN="$(printf '%s' "$CUEFLOW_VERSION" | /usr/bin/sed 's/^v//')"
  MANIFEST_URL="https://github.com/${REPO}/releases/download/v${TAG_CLEAN}/latest-mac.json"
else
  MANIFEST_URL="https://github.com/${REPO}/releases/latest/download/latest-mac.json"
fi

WORK_DIR="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/cueflow-install.XXXXXX")"
cleanup() {
  /bin/rm -rf "$WORK_DIR" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

printf '   • 최신 릴리스 정보 확인 중 (%s)...\n' "$REPO"
MANIFEST_PATH="$WORK_DIR/latest-mac.json"
if ! /usr/bin/curl -fsSL "$MANIFEST_URL" -o "$MANIFEST_PATH"; then
  printf '❌ 오류: 업데이트 매니페스트를 불러오지 못했습니다 (%s).\n   인터넷 연결을 확인한 뒤 다시 시도해 주세요.\n' "$MANIFEST_URL" >&2
  exit 1
fi

parse_json_string() {
  KEY="$1"
  /usr/bin/sed -n "s/.*\"${KEY}\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "$MANIFEST_PATH" | /usr/bin/head -n 1
}

VERSION="$(parse_json_string version)"
ZIP_URL="$(parse_json_string zipUrl)"
ZIP_SHA256="$(parse_json_string zipSha256)"

if [ -z "$VERSION" ] || [ -z "$ZIP_URL" ]; then
  printf '❌ 오류: 릴리스 매니페스트에서 macOS 패키지 URL을 찾을 수 없습니다.\n' >&2
  exit 1
fi

case "$ZIP_SHA256" in
  ""|*[!0123456789abcdefABCDEF]*)
    SHA256_VALID=0
    ;;
  *)
    if [ "${#ZIP_SHA256}" -eq 64 ]; then
      SHA256_VALID=1
    else
      SHA256_VALID=0
    fi
    ;;
esac
if [ "$SHA256_VALID" != "1" ]; then
  printf '❌ 오류: 릴리스 매니페스트에 유효한 SHA-256 무결성 해시(64자리 16진수)가 없습니다.\n   보안을 위해 무결성 검증 없이는 설치를 진행할 수 없습니다.\n' >&2
  exit 1
fi

printf '   • CueFlow v%s 패키지 다운로드 중 (브라우저 격리 없음)...\n' "$VERSION"
ZIP_PATH="$WORK_DIR/CueFlow-${VERSION}.zip"
/usr/bin/curl -fL --progress-bar "$ZIP_URL" -o "$ZIP_PATH"

if [ -x /usr/bin/shasum ]; then
  ACTUAL_SHA256="$(/usr/bin/shasum -a 256 "$ZIP_PATH" | /usr/bin/awk '{print $1}')"
else
  ACTUAL_SHA256="$(/usr/bin/openssl dgst -sha256 "$ZIP_PATH" | /usr/bin/awk '{print $NF}')"
fi
EXPECTED_LOWER="$(printf '%s' "$ZIP_SHA256" | /usr/bin/tr 'A-F' 'a-f')"
ACTUAL_LOWER="$(printf '%s' "$ACTUAL_SHA256" | /usr/bin/tr 'A-F' 'a-f')"
if [ -z "$ACTUAL_LOWER" ] || [ "$ACTUAL_LOWER" != "$EXPECTED_LOWER" ]; then
  printf '❌ 오류: SHA-256 무결성 검증 실패!\n   예상: %s\n   실제: %s\n' "$EXPECTED_LOWER" "$ACTUAL_LOWER" >&2
  exit 1
fi
printf '   • SHA-256 무결성 검증 통과 ✓\n'

printf '   • 앱 번들 압축 해제 및 보안 최적화 중...\n'
UNZIP_DIR="$WORK_DIR/unzip"
STAGE_DIR="$WORK_DIR/stage"
/bin/mkdir -p "$UNZIP_DIR" "$STAGE_DIR"
/usr/bin/ditto -x -k "$ZIP_PATH" "$UNZIP_DIR"
/bin/rm -f "$ZIP_PATH"

EXTRACTED_APP=""
for CANDIDATE in "$UNZIP_DIR"/*.app; do
  if [ -d "$CANDIDATE" ]; then
    EXTRACTED_APP="$CANDIDATE"
    break
  fi
done

if [ -z "$EXTRACTED_APP" ] || [ ! -f "$EXTRACTED_APP/Contents/Info.plist" ]; then
  printf '❌ 오류: 압축 해제된 패키지에서 CueFlow.app 번들을 찾을 수 없습니다.\n' >&2
  exit 1
fi

STAGE_APP="$STAGE_DIR/CueFlow.app"
/usr/bin/ditto --norsrc --noextattr --noacl --noqtn "$EXTRACTED_APP" "$STAGE_APP"
/bin/rm -rf "$UNZIP_DIR"
/bin/chmod -R u+w "$STAGE_APP" 2>/dev/null || true
/usr/bin/xattr -cr "$STAGE_APP" 2>/dev/null || true

# 비개발자 맥북에서 Xcode Command Line Tools 설치 팝업을 절대 띄우지 않고 codesign_allocate 보유 여부 판별
CAN_LOCAL_RESIGN=0
if DEV_DIR="$(/usr/bin/xcode-select -p 2>/dev/null)" && [ -n "$DEV_DIR" ] && [ -d "$DEV_DIR" ]; then
  if [ -x "$DEV_DIR/usr/bin/codesign_allocate" ] || [ -x "$DEV_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/codesign_allocate" ]; then
    CAN_LOCAL_RESIGN=1
  fi
fi

SIG_INFO="$(/usr/bin/codesign -dv --verbose=2 "$STAGE_APP" 2>&1 || true)"
case "$SIG_INFO" in
  *"Signature=adhoc"*) IS_ADHOC=1 ;;
  *) IS_ADHOC=0 ;;
esac

try_local_fresh_cdhash_resign() {
  THIN_APP="$WORK_DIR/thinned/CueFlow.app"
  /bin/mkdir -p "$WORK_DIR/thinned"
  /usr/bin/ditto --arch "$ARCH" --norsrc --noextattr --noacl --noqtn "$STAGE_APP" "$THIN_APP" 2>/dev/null || return 1
  /bin/chmod -R u+w "$THIN_APP" 2>/dev/null || true
  /usr/bin/xattr -cr "$THIN_APP" 2>/dev/null || true
  NONCE="$(/usr/bin/uuidgen)"

  /usr/bin/find "$THIN_APP" -type f -name "Info.plist" > "$WORK_DIR/plists.txt"
  while IFS= read -r P; do
    [ -n "$P" ] && /usr/bin/plutil -replace CFLocalBuildNonce -string "$NONCE" "$P" 2>/dev/null || return 1
  done < "$WORK_DIR/plists.txt"

  IDX=0
  /usr/bin/find "$THIN_APP" -type f > "$WORK_DIR/allfiles.txt"
  while IFS= read -r F; do
    [ -z "$F" ] && continue
    case "$F" in
      *.app/Contents/MacOS/*) continue ;;
      *"/Electron Framework.framework/Versions/A/Electron Framework") continue ;;
      *"/Mantle.framework/Versions/A/Mantle") continue ;;
      *"/ReactiveObjC.framework/Versions/A/ReactiveObjC") continue ;;
      *"/Squirrel.framework/Versions/A/Squirrel") continue ;;
    esac
    if /usr/bin/file -b "$F" 2>/dev/null | /usr/bin/grep -q "^Mach-O"; then
      IDX=$((IDX + 1))
      /bin/chmod 755 "$F" 2>/dev/null || true
      /usr/bin/codesign --force --identifier "kr.cueflow.local.${NONCE}.${IDX}" --sign - "$F" >/dev/null 2>&1 || return 1
    fi
  done < "$WORK_DIR/allfiles.txt"

  ENT_PATH="$WORK_DIR/entitlements.plist"
  printf '%s\n' \
    '<?xml version="1.0" encoding="UTF-8"?>' \
    '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' \
    '<plist version="1.0">' \
    '  <dict>' \
    '    <key>com.apple.security.cs.allow-jit</key>' \
    '    <true/>' \
    '    <key>com.apple.security.cs.allow-unsigned-executable-memory</key>' \
    '    <true/>' \
    '    <key>com.apple.security.cs.disable-library-validation</key>' \
    '    <true/>' \
    '    <key>com.apple.security.device.audio-input</key>' \
    '    <true/>' \
    '    <key>com.apple.security.automation.apple-events</key>' \
    '    <true/>' \
    '  </dict>' \
    '</plist>' \
    > "$ENT_PATH"

  FW_DIR="$THIN_APP/Contents/Frameworks"
  for B in "Electron Framework.framework" "Mantle.framework" "ReactiveObjC.framework" "Squirrel.framework"; do
    if [ -d "$FW_DIR/$B" ]; then
      /usr/bin/codesign --force --sign - "$FW_DIR/$B" >/dev/null 2>&1 || return 1
    fi
  done
  for H in "CueFlow Helper.app" "CueFlow Helper (GPU).app" "CueFlow Helper (Plugin).app" "CueFlow Helper (Renderer).app"; do
    if [ -d "$FW_DIR/$H" ]; then
      /usr/bin/codesign --force --entitlements "$ENT_PATH" --sign - "$FW_DIR/$H" >/dev/null 2>&1 || return 1
    fi
  done
  /usr/bin/codesign --force --entitlements "$ENT_PATH" --sign - "$THIN_APP" >/dev/null 2>&1 || return 1
  /usr/bin/codesign --verify --deep --strict "$THIN_APP" >/dev/null 2>&1 || return 1

  /bin/rm -rf "$STAGE_APP"
  /bin/mv "$THIN_APP" "$STAGE_APP"
  return 0
}

if [ "$IS_ADHOC" = "1" ] && [ "$CAN_LOCAL_RESIGN" = "1" ]; then
  if try_local_fresh_cdhash_resign; then
    printf '   • %s 전용 로컬 고유 CDHash 서명 최적화 완료 ✓\n' "$ARCH"
  else
    /bin/rm -rf "$WORK_DIR/thinned" 2>/dev/null || true
  fi
fi

/usr/bin/codesign --verify --deep --strict "$STAGE_APP" >/dev/null 2>&1

# 기존 실행 중이거나 _dyld_start 에 멈춰 있던 구 프로세스, 네이티브 헬퍼 및 잠금 파일 정리
/usr/bin/killall -9 "CueFlow" "CueFlow Helper" "CueFlow Helper (GPU)" "CueFlow Helper (Plugin)" "CueFlow Helper (Renderer)" 2>/dev/null || true
/usr/bin/killall -9 "cueflow-speech-helper" "cueflow-display-helper" "cueflow-keynote-agent" 2>/dev/null || true
if [ -d "$HOME/Library/Application Support/CueFlow" ]; then
  /usr/bin/find "$HOME/Library/Application Support/CueFlow" -maxdepth 1 -name 'Singleton*' -delete 2>/dev/null || true
fi

/bin/mkdir -p "$INSTALL_DIR"
/bin/rm -rf "$DEST_APP"
/bin/mv "$STAGE_APP" "$DEST_APP"

# 이전에 브라우저 .dmg 드래그로 syspolicyd 경로 캐시가 오염된 /Applications/CueFlow.app 중복본이 있고 쓰기 가능하면 함께 정리
if [ "$DEST_APP" != "/Applications/CueFlow.app" ] && [ -d "/Applications/CueFlow.app" ] && [ -w "/Applications/CueFlow.app" ]; then
  /bin/rm -rf "/Applications/CueFlow.app" 2>/dev/null || true
fi

printf '\n✅ CueFlow v%s 설치가 완료되었습니다!\n' "$VERSION"
printf '   • 설치 위치: %s\n' "$DEST_APP"
printf '   • 빠른 실행: Spotlight(⌘ + Space)에서 "CueFlow" 검색, 또는 열린 Dock 아이콘 우클릭 → [옵션 → Dock에 유지]\n'
printf '   • 자동 업데이트: 다음 버전부터는 앱 상단 [설정 ⚙️ → 소프트웨어 업데이트]에서 클릭 한 번으로 업데이트됩니다.\n\n'

if [ "${CUEFLOW_NO_OPEN:-0}" != "1" ]; then
  printf '🚀 CueFlow를 실행합니다...\n'
  /usr/bin/open -a "$DEST_APP"
fi
