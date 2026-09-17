#!/system/bin/sh
# AUST 校园网自动登录（Android / curl，兼容 adb shell 与 Termux）
# 用法: sh autologin.sh [--check|--force|--once]
#
# Android 双网关键：必须走 wlan0，否则蜂窝会让 generate_204 误判「已联网」。

set -eu
ROOT="$(cd "$(dirname "$0")" && pwd)"
CONFIG="${ROOT}/config.yml"
LOG_DIR="${ROOT}/logs"
LOG_FILE="${LOG_DIR}/campus-login.log"
PORTAL="http://10.255.0.19"
LOGIN_URL="${PORTAL}/drcom/login"

# 优先绑定校园网网卡；无 wlan0 时退回默认路由（单网卡/已认证场景）
IFACE=""
if [ -d /sys/class/net/wlan0 ]; then
  IFACE="wlan0"
fi
curl_if() {
  if [ -n "$IFACE" ]; then
    curl --interface "$IFACE" "$@"
  else
    curl "$@"
  fi
}

mkdir -p "$LOG_DIR"

bj_now() { TZ=Asia/Shanghai date '+%Y-%m-%d %H:%M:%S'; }
log() {
  line="$(bj_now) $*"
  echo "$line"
  echo "$line" >> "$LOG_FILE"
}

yaml_get() {
  key="$1"
  sed -n "s/^${key}:[[:space:]]*//p" "$CONFIG" | head -n 1 | sed "s/^['\"]//;s/['\"]$//"
}

need_config() {
  if [ ! -f "$CONFIG" ]; then
    log "错误：缺少 config.yml，请复制 config.yml.example"
    exit 1
  fi
}

isp_suffix() {
  case "$(echo "$1" | tr '[:upper:]' '[:lower:]')" in
    unicom) echo "@unicom" ;;
    telecom|aust) echo "@aust" ;;
    mobile|cmcc) echo "@cmcc" ;;
    jzg|staff) echo "@jzg" ;;
    *) echo "@aust" ;;
  esac
}

build_username() {
  user="$(yaml_get username)"
  case "$user" in
    *@*) echo "$user"; return ;;
  esac
  isp="$(yaml_get isp)"
  [ -n "$isp" ] || isp="telecom"
  echo "${user}$(isp_suffix "$isp")"
}

probe_internet() {
  code="$(curl_if -s -o /dev/null -w '%{http_code}' --max-time 5 \
    --max-redirs 0 \
    'http://connectivitycheck.gstatic.com/generate_204' 2>/dev/null || echo 000)"
  [ "$code" = "204" ] && return 0

  body="$(curl_if -s --max-time 5 --max-redirs 0 \
    'http://www.msftconnecttest.com/connecttest.txt' 2>/dev/null || true)"
  case "$body" in
    *"Microsoft Connect Test"*) return 0 ;;
  esac
  return 1
}

portal_status() {
  body="$(curl_if -sL --max-time 5 "${PORTAL}/" 2>/dev/null || true)"
  if [ -z "$body" ]; then
    echo "unreachable"
    return
  fi
  case "$body" in
    *"Dr.COMWebLoginID_1"*) echo "online"; return ;;
    *"Dr.COMWebLoginID_0"*) echo "offline"; return ;;
  esac
  echo "$body" | grep -qi 'drcom' || { echo "unknown"; return; }
  if echo "$body" | grep -qi 'upass'; then
    echo "offline"
  elif echo "$body" | grep -qi 'login'; then
    echo "offline"
  else
    echo "unknown"
  fi
}

is_online() {
  if probe_internet; then
    return 0
  fi
  p="$(portal_status)"
  [ "$p" = "online" ]
}

do_login() {
  user="$(build_username)"
  pass="$(yaml_get password)"
  mk="$(yaml_get mk_key)"
  [ -n "$mk" ] || mk="123456"

  resp="$(curl_if -sG --max-time 10 \
    --data-urlencode "callback=dr1003" \
    --data-urlencode "DDDDD=${user}" \
    --data-urlencode "upass=${pass}" \
    --data-urlencode "0MKKey=${mk}" \
    "$LOGIN_URL" 2>/dev/null || true)"

  short="$(printf '%s' "$resp" | cut -c1-200)"
  log "登录响应: $short"
  printf '%s' "$resp" | grep -q '"result"[[:space:]]*:[[:space:]]*1'
}

run_check() {
  need_config
  if [ -n "$IFACE" ]; then
    log "网卡绑定=$IFACE"
  else
    log "网卡绑定=默认路由"
  fi
  if probe_internet; then
    log "外网探测=通过"
  else
    log "外网探测=失败"
  fi
  log "门户状态=$(portal_status)"
  if is_online; then
    log "综合判定=在线"
    exit 0
  fi
  log "综合判定=离线"
  exit 1
}

run_once() {
  force="${1:-0}"
  need_config
  if [ -n "$IFACE" ]; then
    log "网卡绑定=$IFACE"
  fi
  log "检查网络状态..."
  if is_online && [ "$force" != "1" ]; then
    log "网络已连接，无需登录"
    exit 0
  fi
  log "开始登录..."
  if ! do_login; then
    log "登录失败"
    exit 1
  fi
  delay="$(yaml_get verify_delay)"
  [ -n "$delay" ] || delay=2
  sleep "$delay"
  if is_online; then
    log "登录成功，外网已恢复"
    exit 0
  fi
  log "登录后仍未连通"
  exit 2
}

mode="${1:---once}"
case "$mode" in
  --check) run_check ;;
  --force) run_once 1 ;;
  --once|"") run_once 0 ;;
  *) echo "用法: $0 [--check|--once|--force]"; exit 1 ;;
esac
