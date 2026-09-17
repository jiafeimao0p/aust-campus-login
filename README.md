# 安徽理工大学(AUST)校园网自动登录

专供安理工 Dr.COM Web 认证，支持联通 / 电信 / 移动 / 教职工。

## 快速开始

```powershell
cd D:\wifi\aust-campus-login
pip install -r requirements.txt
copy config.yml.example config.yml   # 首次
# 编辑 config.yml 填入学号密码
```

**双击 [`管理.bat`](管理.bat)** 打开交互菜单，所有操作都在里面完成。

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
> 如果你删了/挪了虚拟环境，重新双击一次 `开机登录-安装.bat` 以修正路径即可。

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
