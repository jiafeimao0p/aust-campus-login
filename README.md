# 安徽理工大学(AUST)校园网自动登录

专供安理工 Dr.COM Web 认证，支持联通 / 电信 / 移动 / 教职工。

## 快速开始

```powershell
cd E:\projects\development\aust-campus-login
copy config.yml.example config.yml   # 首次
# 编辑 config.yml 填入学号密码
```

**双击 [`安装依赖.bat`](安装依赖.bat)** 重建运行环境（首次 / 环境损坏 / 迁移后都要跑一次），
然后**双击 [`管理.bat`](管理.bat)** 打开交互菜单，所有操作都在里面完成。

## 环境依赖（重要）

| 项 | 值 |
|----|----|
| 解释器 | Python 3.13.12，由 **uv** 管理（`UV_PYTHON_INSTALL_DIR=E:\dev\uv\python`） |
| 项目环境 | `<项目>\.venv\Scripts\python.exe`（常规运行）/ `pythonw.exe`（计划任务静默运行） |
| 依赖 | `requests`、`pyyaml`（见 `requirements.txt`） |

- 所有 `*.bat` **显式调用 `.venv\Scripts\python.exe`，不依赖 PATH**。本机 PATH 上的 `python`
  只剩微软商店占位别名，调用它会立刻以 9009 退出 —— 这就是「双击 bat 闪退」的成因。
- `*.bat` 一律 **CRLF 行尾 + UTF-8 无 BOM**，且**不写多行 `if (...)` 块**（改用 `goto`）。
  `.gitattributes` 用 `*.bat text eol=crlf` 强约束，**与 `core.autocrlf` 无关**，任何平台检出都是 CRLF。
- **根因（已实测复现）**：`cmd.exe` 读取「LF 行尾 + UTF-8 中文多字节 + `chcp 65001`」的批处理时
  **行偏移会错位，吃掉下一行的行首字节**：
  `net session >nul 2>&1` 被切成 `net session >` + `nul 2>&1`（报 `'nul' is not recognized`），
  `echo 安装…需要管理员权限…` 丢掉 `echo` 且中文被截断成乱码后当命令执行。
  若提权语句因此脱离判断，就会**无限自我提权重启（管理员窗口疯狂闪窗）**。
  （纯 ASCII 的同结构 bat 在 LF 下正常，所以这是多字节特有的错位，不是普通 LF 问题。）
- 提权脚本另加了**一次性闸门**：提权后的实例带 `--elev` 参数回来、直接进主流程，
  即使行首被吃掉也不可能二次提权 —— 从结构上杜绝自循环。
- `.venv` 的基础解释器路径写死在 `.venv\pyvenv.cfg`。**移动/删除 `E:\dev\uv\python` 会让 `.venv` 彻底失效**
  （报 `did not find executable at ...`），必须重跑 `安装依赖.bat`。
- `E:\dev\uv\python\cpython-3.13-windows-x86_64-none` 是指向 `cpython-3.13.12-windows-x86_64-none` 的
  **Junction（目录联接）**，两者是同一份安装。
- 环境坏了（双击 bat 报「虚拟环境已损坏」）→ 双击 `安装依赖.bat`：
  `uv python install 3.13` → 必要时 `--reinstall` 重下 → `python -m venv --clear .venv` → `pip install -r requirements.txt`。

## 迁移 / 换机器后必做

计划任务里存的是**绝对路径**（`Execute` / `Arguments` / `WorkingDirectory` 三处），
项目换目录后任务不会自动跟随，表现为开机后静默失败（`LastTaskResult = 0x80070002` 文件未找到）：

1. 双击 `安装依赖.bat` 重建 `.venv`
2. 双击 `开机登录-安装.bat` 重注册计划任务（会自己请求提权）
3. 校验：`Get-ScheduledTask -TaskName AUST-Campus-Login-Boot | Get-ScheduledTaskInfo`，看 `LastTaskResult` 为 `0`

## 交互菜单

```
========== AUST 校园网 ==========
网络状态 / 门户状态 / 自动保活 / 计划任务 / 开机登录 / 最近日志
================================
[1] 立即检测并登录（单次）
[2] 开启后台保活（静默，每5分钟）
[3] 关闭后台保活
[4] 前台守护（本窗口循环）
[5] 查看最近 10 条日志
[6] 安装/更新开机登录服务（开机自动登录，最多 2 次）
[7] 卸载开机登录服务
[8] 断开连接（退出门户登录）
```

## 开机登录服务（推荐用法）

双击 [`开机登录-安装.bat`](开机登录-安装.bat)（会自己请求管理员权限）即可。之后每次开机/登录，
计划任务 `AUST-Campus-Login-Boot` 会静默跑一次 `AutoLogin.py --boot`：等网络就绪（最多 90s，不计次）
→ 登录，**最多 2 次尝试**（第 1 次失败后隔 5s 再试），两次都失败就结束，不循环、不定时重试；
失败会弹气泡提示，同一次开机内两个触发只真心跑一次。菜单 `[6]` / `[7]` 可安装 / 卸载。

## 使用场景

| 场景 | 操作 |
|------|------|
| 开机自动登录（推荐） | 双击 `开机登录-安装.bat`，之后不用管 |
| 手动登录一次 | 菜单 `[1]`，或双击 `运行.bat` |
| 手动断开（注销） | 菜单 `[8]`，或 `python AutoLogin.py --logout` |
| 晚上 / 挂机静默保活 | 菜单 `[2]`（需管理员权限注册计划任务） |
| 白天 / 不想后台跑 | 菜单 `[3]` |
| 前台调试循环检测 | 菜单 `[4]` 或 `守护模式.bat`（会自动暂停计划任务） |

## 命令行（可选）

下表以 `python` 指代 `.venv\Scripts\python.exe`（在项目目录里操作时直接双击对应 bat 即可）。

| 命令 | 说明 |
|------|------|
| `python AutoLogin.py --menu` | 交互菜单 |
| `python AutoLogin.py --once` | 单次检测并登录 |
| `python AutoLogin.py --boot` | 开机登录流程（最多 2 次尝试，失败即结束） |
| `python AutoLogin.py --install-boot` / `--uninstall-boot` | 安装 / 卸载开机登录计划任务（需管理员） |
| `python AutoLogin.py --check` | 仅检测状态 |
| `python AutoLogin.py --logout` | 断开连接（注销门户登录） |
| `python AutoLogin.py --watch` | 前台守护循环 |

计划任务：

| 任务名 | 触发 | 动作 |
|--------|------|------|
| `AUST-Campus-Login-Boot` | 开机 +30s、登录 +30s | `pythonw AutoLogin.py --boot --quiet`（最高权限） |
| `AUST-Campus-Login-Watchdog` | 开机 +1min、每 5 分钟 | `pythonw AutoLogin.py --once --scheduled --quiet`（受 `auto_keepalive` 控制） |

> 任务里的 pythonw 路径会优先用项目自带的 `.venv\Scripts\pythonw.exe`；
> 如果你删了/挪了虚拟环境，**或项目目录本身被移动/改名**，重新双击一次 `开机登录-安装.bat` 以修正路径即可。

日志：`logs/campus-login.log`；开机流程去重标记：`logs/.last-boot-login`

## 检测原理

1. **外网探测**：`generate_204` / `msftconnecttest`，只有真连通才算在线  
2. **门户检测**：读取 `10.255.0.19` 页面中的 `Dr.COMWebLoginID_1` / `_0`  
3. **登录方式**：Dr.COM 标准 GET + JSON 回调  

## 运营商对照

| isp 值 | 后缀 |
|--------|------|
| unicom | @unicom |
| telecom | @aust |
| mobile | @cmcc |
| jzg | @jzg |

## 可选：登录成功后执行命令

在 `config.yml` 中设置：

```yaml
post_login_cmd: "pm2 restart cloudflared"
```

## 彻底删除计划任务

```powershell
Unregister-ScheduledTask -TaskName "AUST-Campus-Login-Boot" -Confirm:$false
Unregister-ScheduledTask -TaskName "AUST-Campus-Login-Watchdog" -Confirm:$false
```

## 配置文件新增项（`config.yml`，均可不写，走默认值）

```yaml
boot_wait_network: 90     # 等门户可连的秒数（不计入 2 次尝试）
boot_guard_seconds: 600   # 同一次开机内的去重窗口；0 = 每次触发都跑
retry_wait: 5             # 第 1 次失败后隔几秒再试第 2 次
```

## 免责声明

仅供安理工在校师生学习交流，请遵守学校相关规定。
