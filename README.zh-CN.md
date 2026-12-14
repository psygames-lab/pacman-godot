# Pacman · 吃豆人

[English](README.md) · [Godot 工程](project.godot) · [事件目录](telemetry/event_catalog.json) · [SDK 版本](addons/psygodot/UPSTREAM.md)

## 直接开玩

用 Godot 4.6.2 打开 `project.godot`，按 **F5**，再按回车选择 **PLAY**。默认以游客身份开局，无需建档或连接设备。用方向键和回车选择，也可以用鼠标点击。按 **Esc** 返回上一级。

- **PLAYERS → NEW PLAYER** 输入三位英文字母作为本地昵称。下次可以选已有玩家，或选 **GUEST** 切回游客。
- **HIGH SCORES** 显示前五名玩家的个人最高分。正常打完一局才更新成绩。游客、提前退出和研究对局均不上榜。
- **OPTIONS** 可开关游戏音效。**STUDY TOOLS** 是独立的一级菜单。按 **F2** 结束当前对局并返回主菜单。

`user://arcade.cfg` 只在本机保留上次选择的玩家、各玩家最高分和音效设置。研究对局单独使用被试代号，游戏不会将昵称填入研究记录。

## 一分钟体验两段实验

1. 启动时默认关闭行为日志和视频。取得知情同意后，从主菜单打开 **STUDY TOOLS**。输入 **Sub ID** 自动开启 **Gameplay log**。默认不开启录像或设备打标，纯行为采集无需配对码。
2. 要试跑两段实验，打开 **Start a new block after each pause**，点击 **Done**。主菜单按钮变为绿色的 **STUDY TOOLS · CONFIGURED**，下方显示 **BEHAVIOR ONLY**。清空代号或关闭日志并点 **Done**，按钮恢复原样。
3. 选择 **PLAY** 后自动开始记录。左上角的 **LOG** 表示行为日志，**REC** 表示同时录像。按空格开始第一段，移动几格后按 **P** 休息，再按 **P** 开始第二段。休息时会话时钟和轨迹采样继续，角色保持静止。
4. 按 **F2** 结束本局并返回主菜单查看保存结果。下一局沿用当前设置。要停止后续采集，请清空 **Sub ID** 或关闭 **Gameplay log**。退出应用后不保留代号或开关状态。
5. 从 **STUDY TOOLS → Sessions** 选一局，点 **Replay** 回放轨迹、**View log** 查看摘要，或点 **Open files** 打开原始文件目录。

每局在 `output/` 生成 `Pacman_本地日期_时间_代号_短编号.log`，包含记录条数、视频状态和原始文件路径。代号会出现在文件名中，请避免使用真实姓名。`gd_` 目录保留 SDK 和 PsyBridge 的共用会话编号。只有行为日志时，可以回放轨迹，没有视频文件。

## 设备同步

以下命令按 `godotgames/games/pacman` 目录编写，`psybridge`、`psyspec`、`psygodot` 与 `godotgames` 同级。单独克隆时可在工作区运行 `git clone https://github.com/psygames-lab/pacman.git godotgames/games/pacman`。普通游戏和纯行为采集可在任意目录运行。

纯行为采集只需 Godot。使用设备时，在游戏目录用 Python 3.11 以上版本安装一次依赖。

```sh
python -m pip install -e "../../../psybridge[devices]" -r ../../../psyspec/requirements.txt
```

按 **F5**，打开 **Study Tools** 并输入 Sub ID。选择 **Mock markers** 就能在没有硬件的情况下验证标记流程。开启录像或选择打标方式会自动启动本机 PsyBridge 并检查状态。程序依次查找 `PSYBRIDGE_PYTHON` 指定的解释器、工作区 `.local/fwenv` 和系统 Python。使用独立环境时可指定解释器绝对路径。

- **Video via OBS** 会检查 OBS 录制状态。Windows 托管模式可自动启动 `%LOCALAPPDATA%/PsyGodotCapture/obs` 下已有的便携版 OBS，读取它已启用的 WebSocket 配置。使用常规安装版时请先启动 OBS 并开启 WebSocket，如有密码，在启动 Godot 前设置 `PSY_OBS_PASSWORD`。连接库 `obsws-python` 需安装在 Bridge 使用的虚拟环境中，隔离模式不加载用户级依赖。排除故障后点 **Recheck**。
- **Done** 保存配置，**Play** 开始采集。准备时按 **F2** 或 **Esc** 取消。**Behavior only** 保留被试代号和行为日志，同时关闭录像、打标和游戏启动的服务。
- 仅在自行启动本机服务时选择 **Advanced → Use external PsyBridge**，输入端口和服务提供的访问密钥。退出游戏不会停止外部服务。原有 [run_lab.py](run_lab.py) 仍可自动传入端口和密钥。

## Windows 视频研究包

目标电脑参见[视频设置](VIDEO.md)。在本目录使用全新的 Python 3.11+ 虚拟环境、同级 PsyBridge 源码和 Godot 4.6.2 Windows 导出模板。若 Godot 未加入 PATH，请设置 `GODOT_PATH`。

```powershell
python -m pip install "../../../psybridge[devices]" "pyinstaller>=6,<7"
python build_windows.py
```

脚本将独立版 PsyBridge 放在游戏旁，通过导出的程序执行 `--headless -- --check-video`，检查输出目录写权限、随包服务和 OBS 授权与空闲状态。失败时不会生成新的 `builds/Pacman-Windows.zip`。直接从 Godot 导出会跳过打包与检查。研究包固定使用随附服务，无需开发机 Python 环境。

每台目标电脑都应通过 **Study Tools → Video via OBS → Recheck** 重新检查。还需单独验证实际场景画面与声音。

## 事件码表与测试

1. 在 **Study** 输入被试代号，从 **Marker output** 选择输出设备。无硬件时可以选择 **Mock markers**。
2. 打开 **Event markers**，为十类游戏事件设置互不重复的 1–255 整数。241、242、243 留给同步脉冲。**Restore defaults** 恢复默认值，退出游戏后重置。
3. 在 **Test code** 中输入数字，点 **Send test marker** 发送一次。独立的 `test_pacman_*` 会话只在 Bridge 端保留测试记录，不带被试代号，不录视频。Mock 只模拟发送。LSL 测试时在 15 秒内接入测试流，正式开局时重新连接正式流。
4. **Done → Play** 开始正式采集。默认两段实验在没有掉命或特殊道具的情况下，标记顺序为 **241 → 10 → 11 → 12 → 242**，不含测试码。
5. 修改过码表的对局会保存专属的 `marker_config.json`、`mapping.json` 和 `events.json`。用会话目录下的文件做 PsySpec 校验和 HED 转换。仓库内的默认码表不会被覆盖。

### 设备选项

- 选择 **LSL**，开始录制后在 15 秒内接入 PsyGames 标记流，源 ID 为本次会话 ID。
- 选择 **Serial loopback** 使用软件回环。选择 **Serial** 时输入设备端口，例如 `COM3`。自动检查只确认端口存在，实际收码请在接收端核对。
- 在 OBS 中配置场景并开启 WebSocket，按需为服务设置 `PSY_OBS_PASSWORD`。在游戏中打开 **Video via OBS**。手动启动外部服务时需要追加 `--obs`。录像成功后文件位于 `output/bridge/<session_id>/gameplay.*`。可点 **Video folder** 打开对应目录。自定义 Bridge 输出目录时请到对应目录查看。新会话由 PsyBridge 管理录像，不再生成旧版 `bench.html` 和 `media.json`。
- 自动开始纯行为采集可用 `godot --path . -- --psygodot --participant=P001 --study-blocks`。配对后可追加 `--driver=mock`。用 `--output-dir=pilot` 修改保存目录，相对路径以工程或导出的可执行文件所在目录为准。

每局默认写入 `output/<session_id>/`。检查清单中的 `recording.complete`、丢弃计数和设备模式下的 `transport.status`。按上面的命令启动服务时，同一局的 `bridge.json` 和 `markers.jsonl` 位于 `output/bridge/<session_id>/`。若设备连接中断，游戏会停止并返回研究工具。保留的轨迹可用于排查。

## 回放、标注与特征导出

在 **Study Tools → Sessions → Replay** 中，键盘随时间轴同步显示。打开 **Simulate input** 会在隔离的游戏实例中按原始种子和每步输入重新运行。**Verified** 表示所有采样步的记录字段一致。出现差异时界面显示首个偏差步，并继续显示原始记录。旧日志仍可查看已有轨迹和方向键事件，无需 OBS 或设备配对。事件目录 1.2.0 将 `input_raw` 和 `input_step` 保留在原始 JSONL 中，不额外发送 EEG 标记或重复导出 HED 事件。

要导入其他位置的记录，在 **Sessions** 中点 **Browse**，选择 `*_raw_events.jsonl`。配对的 `*_session_manifest.json` 需在同一目录。界面按游戏会话时钟播放，支持拖动时间轴、逐样本步进、跳到下一条行为事件以及 0.25、0.5、1、2 倍速。未启用轨迹的历史记录只显示最近一次事件中的玩家格位置；有轨迹时显示最近一次已记录样本。回放是观察到的游戏状态，不包含屏幕呈现或音频的物理起始时间。

输入标注者代号和标签，点 **保存标注** 创建点标注；也可先 **设区间起点**，移动到终点，再保存。每条标注独立存入同目录的 `*_annotations/`，包含会话 ID、起止原始事件 ID 和起止微秒时间。重新打开后可从标注列表跳回起点。多人可对同一段行为独立编码。

**导出特征** 在同目录生成 `*_features.tsv`，每行与一个原始事件 ID 对应，可按会话、事件 ID 或时间区间与标注关联。包括按键、玩家和四鬼坐标、实际朝向变化、相邻样本时间差和位移。坐标和距离单位为格，计时单位见列名。最近威胁距离取正在游走且未受惊的鬼到玩家的最小直线距离，两者同处横向隧道行时考虑左右贯通；冻结且仍可造成碰撞的鬼也计入。该指标不考虑墙体遮挡和绕墙路径。位移仅在同一次生命、连续物理 tick、两帧均可操作时计算。缺失值留空，`heading_changed` 表示该物理步实际改变朝向（含掉头）。同名特征表可从原始数据重新生成。

| 软件事件 | 研究码 |
| --- | --- |
| 起止同步脉冲 | 241、242 |
| 本条生命开始可操作、暂停、恢复 | 10、11、12 |
| 吃能量豆、吃鬼、掉命 | 20、21、22 |
| 拾取任务道具、发放任务奖励 | 30、31 |
| 过关、游戏结束 | 40、41 |

普通豆只记行为事件。事件目录 1.1.0 补充了分段、休息和同步脉冲的 HED 映射。实际 EEG 收码和时钟对齐需在接收端另行验证。

## 玩法

用 Godot 4.6 制作的街机吃豆人复刻。第一关保留经典迷宫的 240 粒普通豆和 4 粒能量豆。第 2 至 5 关各有独立迷宫和收集任务。过关保留分数和剩余生命，第 6 关从经典迷宫开始下一轮。画面由程序绘制，音效由程序合成。

- 游戏窗口默认最大化，迷宫随窗口等比缩放。得分、生命和关卡显示在迷宫上方。
- **按住方向键 / WASD** 移动，松开所有方向键会立即停在当前位置。在走廊中按反方向可立即掉头。按住前进键时，可在接近路口时轻点转向；刚过路口中心也能拐进去。迷宫中部的左右出口互通。
- **空格 / P / Esc** 暂停或继续。每次就位后按方向键或空格开始。
- 每局有三条命。普通豆得 10 分，能量豆得 50 分。一次能量效果中连续吃鬼依次得 200、400、800、1600 分。被吃掉的鬼以眼睛形态回巢，出门后恢复威胁。
- 生命用尽后按 **回车 / 空格** 重新开局。

## 关卡与任务

走过道具即可拾取，集齐时立即发放奖励。吃完豆子并收齐该关道具即可过关。迷宫下方显示收集进度，损失一条命仍保留本关进度。

| 关卡 | 收集任务 | 奖励 |
| --- | --- | --- |
| 02 铜锁宝库 | 2 把铜钥匙 | 打开宝箱，加 500 分 |
| 03 冰晶峡谷 | 3 枚冰晶 | 幽灵冻结 5 秒，碰到普通幽灵仍会掉命 |
| 04 脉冲电网 | 3 节电池 | 12 秒内普通豆和能量豆得分翻倍 |
| 05 星环天文台 | 3 枚星章 | 增加 1 条生命，可带到下一轮 |

## 四鬼如何追击

| 幽灵 | 追击时的目标格 |
| --- | --- |
| 红鬼 Blinky | 玩家当前所在格。 |
| 粉鬼 Pinky | 玩家面前第四格。玩家朝上时，目标同时向上、向左偏移四格。 |
| 青鬼 Inky | 取玩家面前第二格作为中点，把红鬼位置绕中点对称，得到目标格。朝上时中点同时向上、向左偏移两格。 |
| 橙鬼 Clyde | 与玩家的直线距离大于或等于八格时追玩家，小于八格时向左下角撤退。 |

四鬼在路口排除原路返回，再选择距目标最近的下一格。距离相同按上、左、下、右取舍。散开阶段各回自己的角落，散开与追击切换时掉头。能量豆暂停阶段计时，受惊的鬼在路口随机选路。各关使用街机第一关的阶段时序，移动速度和受惊时长随关卡调整。

目标格及路口规则参考 Jamey Pittman 的逆向分析。[The Pac-Man Dossier](https://pacman.holenet.info/)

## 验证

```sh
godot --headless --path . --script tests/check_game.gd
godot --headless --path . --script tests/check_replay.gd
godot --headless --path . --script tests/check_startup.gd -- --output-dir=user://startup_tests
python tests/verify_two_blocks.py
python ../../../psygodot/analysis/generate_catalog.py telemetry/event_catalog.json --markers telemetry/marker_config.json --hed-dir analysis/hed --check
```

最后两条命令检查纯行为与 Mock 两段实验、PsySpec 格式、休息轨迹、回放、标记顺序和码表一致性。若 Godot 不在 PATH 中，给 Python 测试设置 `GODOT_PATH`。HED 转换时，将下方的 `<session_id>` 换成实际会话目录名，每次使用新的导出目录。

```powershell
python -m pip install -r ../../../psygodot/analysis/requirements.txt
$session = Get-Item "./output/<session_id>"
$raw = (Get-ChildItem $session.FullName -Filter '*_raw_events.jsonl').FullName
$manifest = (Get-ChildItem $session.FullName -Filter '*_session_manifest.json').FullName
python ../../../psygodot/analysis/validate_events.py $raw --manifest $manifest
$mapping = if (Test-Path "$session/mapping.json") { "$session/mapping.json" } else { "analysis/hed/mapping.json" }
python ../../../psygodot/analysis/convert_hed.py $raw --manifest $manifest --mapping $mapping --output "$session/hed"
```

导出的 `events.tsv` 以游戏会话起点计时，配套 `events.json` 包含 HED 注释。与 EEG 合并前需换算到该次 EEG 记录的时间轴。
