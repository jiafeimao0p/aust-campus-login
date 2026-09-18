# 手机 Agent 交接：AUST 校园网全自动登录

## 目标

在 Android（优先 Termux）实现与 PC 版等价的全自动登录：掉线检测 → Dr.COM 登录 → 周期保活。

## 当前状态（PC 侧）

- 仓库：`E:\projects\development\aust-campus-login`
- 已准备精简包：`mobile/`（无 Windows 计划任务 / 菜单）
- **ADB 当时无设备**（`adb devices` 空），PC agent 未能推送/实测
- 凭据：用户本机有 `config.yml`，**勿把 password 写入文档或聊天**

## 技术核心（必须保留）

### 1. 认证门户

- 基址：`http://10.255.0.19`
- 登录：`GET http://10.255.0.19/drcom/login`
- 参数：
  - `callback=dr1003`
  - `DDDDD=<学号+运营商后缀>`
  - `upass=<密码>`
  - `0MKKey=123456`（默认）
- 成功响应形如：`dr1003({"result":1,...})`，`result==1` 才算成功

### 2. 运营商后缀（安理工专用）

| isp | 账号形态 |
|-----|----------|
| unicom | 学号@unicom |
| telecom | 学号@aust |
| mobile | 学号@cmcc |
| jzg | 学号@jzg |

### 3. 在线判定（双重，防 302 误判）

1. **外网探测**（`allow_redirects=False`）
   - `http://connectivitycheck.gstatic.com/generate_204` → 期望 **204**
   - 或 `http://www.msftconnecttest.com/connecttest.txt` → 正文含 `Microsoft Connect Test`
   - 若 302 且 Location 含 `drcom` / `10.*` / `192.168.*` → **离线**
2. **门户 HTML**
   - 含 `Dr.COMWebLoginID_1` → 已认证
   - 含 `Dr.COMWebLoginID_0` → 未认证

综合：`外网通 OR 门户已认证` → 在线；否则登录。

### 4. 登录后校验

登录成功后 `sleep verify_delay`（默认 2s），再跑一遍 `is_online`。

## 本目录文件

| 文件 | 作用 |
|------|------|
| `autologin.py` | Python 精简版（推荐） |
| `autologin.sh` | curl/bash 版（无 pip 时用） |
| `config.yml.example` | 配置模板 |
| `requirements.txt` | `requests` + `pyyaml` |

## Termux 落地步骤

```bash
# 1. 推送（PC 有 ADB 时）
# adb push mobile /sdcard/aust-campus-login
# 或放到 Termux home: ~/aust-login

pkg update
pkg install python curl
pip install -r requirements.txt
cp config.yml.example config.yml
# 编辑 config.yml 填账号（可用 nano）

python autologin.py --check
python autologin.py --once
python autologin.py --watch   # 前台循环，默认 300s
```

无 Python 时：

```bash
chmod +x autologin.sh
./autologin.sh --check
./autologin.sh --once
```

## 全自动保活（手机侧选型）

按环境选一种即可：

1. **Termux:Boot + `autologin.py --watch`**（开机自启守护，最简单）
2. **`termux-job-scheduler` / cron** 每 5 分钟跑 `--once`
3. **Tasker / MacroDroid**：WiFi 连接校园网 SSID 时触发 `--once`；周期再触发

注意：Android 休眠可能杀后台；需要时开 Termux 电池优化白名单、唤醒锁（`termux-wake-lock`）。

## 验收清单

- [ ] 连校园 WiFi 且未认证时，`--check` 报离线
- [ ] `--once` 后外网可访问（或门户变为 `Dr.COMWebLoginID_1`）
- [ ] 已在线时 `--once` 跳过登录
- [ ] 断网/踢下线后，`--watch` 或定时任务能自动重登
- [ ] 电信账号确认为 `学号@aust`（不是 `@telecom`）

## 已知坑

- 门户 302 不等于已联网（PC 版已修，手机版同样禁止跟随后再当成功）
- 仅内网可达、门户不可达 → 物理断网，不要盲登录刷失败
- 手机需连 **校园 WiFi**；走蜂窝网时 `10.255.0.19` 通常不可达
- **Android 双网卡**：WiFi+蜂窝同时开时，默认路由常走蜂窝，`generate_204` 会误判在线，且门户不可达。`autologin.sh` 已强制 `--interface wlan0`；Python 版需同等绑定（或临时关移动数据测）

## 交接后请回报

1. 运行环境（Termux 版本 / 是否 root）
2. `--check` / `--once` 实测日志摘要（可打码学号）
3. 最终采用的保活方案
