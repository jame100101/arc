# ARC 开发检查点

- v0.0 标签和发行分支实查为 `6c9da17707d97be3aebe5f1894e6d72711e9a91c`，main 实查 `abdaa27caf04b39a4b60be89765a887eb4d34749`，旧草稿 PR #1 为 `9ef22a1419d0ddc4b03785bf262e4aa308c74838`。本阶段选择 v0.0 所含成果建独立开发分支。
- v0.0 CI 已验证 Linux 启动和森林场景、紧凑背包测试及三平台导出。它不证明本开发分支、Windows/Mac 实机或完整战役通过。
- 正式完整任务循环：实现中。原森林已有两箱与电池、启动信标和等待撤离；训练不进长期档。首增量以真实场景事件连接单次出击、成功/失败/放弃、持久结算和下一次部署，不更改现有界面布局。
- 图像基线、六任务、AI 内容、动作逐帧、目标设备实测和最终交付均未验收。以本文件后续记录的精确提交、命令和证据为准。

## 首个松林行动闭环
- **已实现，局部已验证**：仅正常菜单进入松林才建立行动；训练/直接打开地图不污染长期档。使用既有道具交互与撤离信号，经同一场景的有效目标后结算；暂停返回/重部署收尾旧状态。角色选择跨进程保留。结算复用原字体、间距、按钮、整屏均匀变暗，无装饰条或框。
- **Linux 云端、Godot 4.6.3，开发源码测试夹具**：`bash tests/run_campaign_verification.sh . /tmp/arc-campaign-proof`。档案 43 项 / 3 个进程，通过重复奖励、失效写入和备份恢复；正常入口 103 项 / 5 个进程，模拟真实鼠标及 WASD/E，不传送、不设置完成标记：拾取三件、启动中继、等候撤离、结算返回、退出后再次启动、主动放弃、再次撤离不重复奖励。失败由现有生命系统测试接口模拟致死，并经真实按钮重试；不算敌人或真人实战。独立审查发现并修复旧行动结算同步重开结算页而暂停新行动的问题；真实暂停菜单按钮验证局内重新部署后新 ID、旧行动仅结算一次、输入恢复。初测本地夹具缺远端原森林预览图和机器人 GLB。开发 CI 需用完整源树、按同提交保存测试日志及同分辨率对照。
- **开放**：首个结算仍只有松林首通物资，不是仓库/成长/装备准备全部功能。六任务、真实敌人和战斗、地图主线路复验、动作近景、连续实录、各平台实机和最终预发布未完成。
- **下一步**：核该分支精确 GitHub CI；逐幅审查原版与候选帧；接入独立巡逻敌人候选并在松林验证其遮挡、实际路线与受击，再推进第二任务和装备准备/仓库，不改已有工程架构。

- **现有 UI 初步对照**：本地 v0.0 源码夹具四尺寸各 39 项通过、24 图。匹配的 1280×800 候选六个状态（菜单、森林选择、训练 HUD、森林 HUD、背包、暂停设置）RGB 像素完全相同；两边都缺精确森林 PNG/机器人 GLB，不等于完整素材或新增结算界面的视觉验收。完整基线保留精确 v0.0 的独立检出，用 Actions 记录。

## 首类敌人预研，不是正式遭遇
- 未绑定玩家可见任务：侦察机器人行为候选在隔离 Godot 4.6.3 场景验证 22 项，通过遮挡、巡逻、察觉、追踪、搜索、回归和死亡停机；抽象伤害输入，不是正式战斗。
- 实际松林场景碰撞中，独立胶囊诊断无传送地依次覆盖四个候选巡逻角（27,22）（29,22）（29,25）（27,25），高度始终在诊断地板范围；同场景脚本候选不包含正式外观、攻击、绕树导航或玩家发现测试。先以现场路线和受击完成下一任务，再加入正式遭遇配置。
- 测试：导入后执行 `godot --headless --path . --fixed-fps 60 --script res://tests/test_recon.gd` 与 `godot --headless --path . --fixed-fps 60 --script res://tests/test_pine_recon_route.gd`。请使用独立 XDG 用户数据。

- **精确 v0.0 基线首轮**：GitHub Actions 44744497209 校验原资产后，1280×720 和 1280×800 各 42 项通过、每尺寸六张，证据 artifact 14633690007；1080p 软件渲染超过原 150 秒测试上限，1440p 未执行，整轮失败。后续把四尺寸各自独立并行且增加截图运行预算，源码无窗口测试单独运行，未降低证据或断言要求。该证据不用于性能指标。

## 完整素材复验与可选侦察遭遇
- 精确 `cc18bf3` GitHub Actions [44745943565](https://github.com/jame100101/arc/actions/runs/44745943565) 五个作业成功。完整资产双份检出；无窗口档案 43、出击 103、侦察基础 22 和松林路线通过；四尺寸各留下原 v0.0 与开发版的六张实渲染截图，每组 42 检查。软件渲染不是目标设备性能证据，也不是对所有画面逐图验收。
- 松林正常出击已接第一处**可绕过**的侦察机器人遭遇；训练、直接地图入口与原任务条件不变。机器人只在局部活动、视线感知后有发光前摇，攻击复用现有格挡和生命值；已有武器真实射线/扫击受击接口、不同来源序号独立，死亡停机；重新部署换新遭遇。外观是程序化临时模型，不算正式美术或敌人类型全部完成。
- 本地云端夹具 `--mode=verify_recon` 28 项通过：正常菜单进图、E 拾取 / 5 装备、WASD 到林区（无传送）、拾取补给通电、机器人视线接触实际扣血、LMB 经生产射线击中机器人直至停机；鼠标捕获不支持，测试准星使用项目的脚本接口。不是实体外设、GPU 或最终连贯录像。一次并发本地冷加载在 40 秒限制内未完成，不能将它算作回归通过；独立 CI 将与既有主线一起对当前提交复核。
- 下一步：完整素材确认此提交，给第二任务设置独立解锁、记录回收和返营验证。逆行返营路线目前仅是候选，不把原去程证据当回程；敌人近战实操、格挡/遮挡逐场校核、正式外观和听审另验。

## 第二行动：松林中继记录
- 正常撤离结算第一行动后，现有地图选择增加「松林溪谷 · 中继记录」；首开/训练/原松林入口及原界面布局保留。已有完成第一行动的旧档只补解锁，不补发奖励。复用同一场景但按每次加载保存独立任务身份：中继先上线，回程才能拿记录，回南侧营地持续驻留才能撤离；不是复制第一行动的收集数或用远端旧撤离点放行。沿用现有道具模型及界面风格，仅为第二行动提供准确目标、提示、反馈、结算物资名称。
- Linux 云端 Godot 4.6.3 本地夹具：档案两进程 41 项通过；四进程 65 项通过，以真实菜单和合成 WASD/E 跑通第一行动解锁、第二行动出营/启动/返程取记录/返回营地、结算返回及跨进程恢复。不调用直接完成或移动接口；提前按键、缺记录时回营均不放行，两项奖励相互独立。仍待本提交完整素材 CI。更新工作流使仅改场景或资产也触发开发检验。
- 上一检查点 `20d9fc6` 的完整素材 [44750441261](https://github.com/jame100101/arc/actions/runs/44750441261) 五个作业通过。1280×800 同组原始截图实比：主菜单、松林选择与训练 HUD 像素相同；森林 HUD/背包/暂停差异限于场景和小地图。此结论仅及该提交该分辨率，不含第二行动或新结算画面，也不代目标硬件实测。
- 尚未验收：新任务选择与结算的真实像素、连续试玩、后续主任务、敌人/装备及素材和硬件。下一步优先验证新任务选择/结算画面与取消重选，再扩展装备和第三种任务结构。

### 任务入口导航和验收护栏
- 上一提交 0cfbf5b 的完整资产 CI [44758961766](https://github.com/jame100101/arc/actions/runs/44758961766) 五个作业通过，仍只覆盖旧版六种截图状态。新增 1280×800 独立截图测试，用正常流程完成原任务，再选中第二任务并跑到真实结算；原松林缩略图须实载，菜单和结算图必须不同且非空。新截图待 CI 实际运行、逐图检查。
- 第二行动仍只有一个入口时，原有两个地图按钮及新增任务行不改位置、大小、主题。多项已解锁行动共享同一紧凑行，仅用原样式上一项/下一项控件，避免下一行动添加后重叠。用七项合成目录验证鼠标、Tab / Shift+Tab、Enter、循环及返回时不串选，14 项通过；合成目录不算新增任务或玩家路线。
- 独立无窗口检查已确认：共享松林场景在加载中取消和资源已缓存取消后，重选只进第一行动原撤离路线，不生成第二行动回执或奖励。各单独先用实际按键完成第一行动解锁；打包的验证分别 12/13 项通过。测试加入常规 CI，实体设备另验。
- 第三行动候选：两处东侧观察点按自选顺序连续稳定视线完成记录，遮挡或离位中断，然后实走北撤离。东侧胶囊地面闭环已有诊断，但主路线连接、视线、目标及实际玩家完整流程未测，暂未上线。不把森林内节点冒称新地图。

## 第三行动：松林双点观测
- 正常完成第二行动后解锁；旧档只补入口，不补发物资。仍是同一张松林地图，去东坡两处观测点，按住瞄准、持续对准 1.5 秒记录；顺序不限。松手、转开、视线被挡、暂停或离位都清掉未完成进度。两个记录都完成才可由北侧区域停留撤离，首次成功入仓「观测报告 ×1」。本行动不复用旧物资或中继，也不复制第一行动的巡逻敌人。场景使用原松林三脚架道具；HUD 只有原任务位置的文字、定位点与细进度，无新增深色框或横带。
- Linux 云端 Godot 4.6.3、原地形的开发源码夹具：正常入口及前两次成功结算后进入第三行动，使用合成 WASD/E/鼠标按钮，方向由原 CameraRig 接口控制（无头鼠标捕获不等于实体鼠标）。南点先记录、北点后记录；提前抵达撤离点、直接按 E、松开瞄准、转开均不能提前写目标或结算；正常返回菜单与另一进程回读。整条链 101 项通过，含第三行动本身 37 项；服务层另 18 项通过，含旧档去重、重复交互和失败/重部署隔离。另有独立反例：在相同松林场景注入仅用于测试的物理遮挡体，保持右键与正中视线 100 帧仍无记录，去掉后从零计时，第三行动 42 项通过；通过的是遮挡逻辑，不是森林每处树木布置的验收。当前提交完整资产 CI、实渲染观测提示和结算截图待确认。
- 上一提交 `4eb073e` 的完整资产 CI [44770150642](https://github.com/jame100101/arc/actions/runs/44770150642) 五个作业通过。打开并审查了 1280×800 第二行动入口与结算原图：原松林缩略图、正确任务名称和「中继记录 ×1」可见；仅证明该提交、该尺寸、Linux 软件渲染，不等于目标机或完整录像。
- 仍开放：后续三个主任务、其他用途地点和高风险支线、敌人与装备深度、收枪及其他动作逐帧、完整录像、目标机试玩与性能、最终版。保持现有 UI 与 v0.0 不动；下一步推进独立任务场景与进出路线，同时补真实画面和可重复验收。

### 第三行动的完整素材复验
- 精确提交 `94dac1c` [44779477249](https://github.com/jame100101/arc/actions/runs/44779477249) 五个作业通过。1280×800 [两张原图](https://github.com/jame100101/arc/actions/runs/44779477249/artifacts/14651322116) 经实际打开检查；带原素材的第三行动验证 47 项通过。左上任务、中心观测提示、小地图与结算「观测报告 ×1」无重叠，亮地上的细进度线对比稍弱，局部灌木遮住角色躯干。CI 为 Linux 软件渲染，不是录像或实机验收。

## 第四行动：货运转运站 · 恢复调度
- 由第三行动真实结算或既有有效完成档解锁。独立户外货场，有供电柜、实体升降闸门、装卸区、调度台和北环出口，不再复用松林地形。本轮为可玩场景初版；保留共同角色、输入、装备、背包与结算流程。按住交互为闸门送电，闸门升到位后才可操作调度台，从北侧停留撤离，首次入仓「调度清单 ×1」。现有界面不换布局、无新增装饰框。该新入口未加假现场缩略图。
- 在 Godot 4.6.3 云端开发源码夹具，由真实菜单及前 3 场结算进入新场地，再回菜单和独立进程回读。合成 WASD/E 与鼠标按钮，全链 133 项通过；新场景流程 35 项、回读 3 项。实际 W 撞上闭闸门、短按无效、释放清零、升闸 3.7 米后实走通过、发单前停在出口超过 3 秒不撤离、真实结算后只发一份。另验证暂停菜单重新部署 20 项、跨场景启动契约 8 项和几何探测 22 项。早期闸门浮点比较曾阻断调度，已改用可容差比较并通过重测。各项均非玩家手动或设备跑分。
- 精确提交 `cfc4bee` 的完整资产 [44790494865](https://github.com/jame100101/arc/actions/runs/44790494865) 五项作业通过；1280×800 [关闸和结算原图](https://github.com/jame100101/arc/actions/runs/44790494865/artifacts/14655953596) 已打开核对，对应路线与截图 41 项通过。场景为早期美术，截图不能代替升门过程、视频或目标设备验收。

## 第五行动：泄洪渠 · 穿越测线
- 从第四行动实际结算解锁；原有效旧档只补入口，不补发奖励。独立泄洪渠场景，是松林、货运站之后的第三处地点。西侧坡道高桥全程可走但绕远；东侧低桥从退水期起步，水位上涨时可完成已经开始的尝试，进入高流量期即清掉未完成记录。场景灯号和水面可见，水不施加推力、碰撞或伤害。两条路线都须从南岸依序脚踏三个连续区段，再到北岸驻留三秒；只经过出口、跨区跳过或废止记录均不满足目标。首次结算入仓水道测线报告，不改存档 schema。原 UI 布局和样式不改，只添本行动提示和物资文案。
- 云端 Godot 4.6.3 无窗口，正常菜单和合成输入，两个成功分支各从基于实际前四关结算的独立档案出发，无移动注入或改时钟：未解锁 3、东桥 32、西桥 33、涨水失效/到出口不结算/重新部署 33、两次跨进程回读各 3 项。西桥在过流期照常成立；东桥的短路实走有效，等待到过流的反例在实际北岸出口驻留超过三秒仍无奖励。独立几何射线 100 项检查通过；包含前四行动和新增 107 项的本地整套无窗口回归退出码 0。未做实体键鼠/手柄或真机跑分。
- 精确提交 `e4a026d` 的完整资产 [44799634424](https://github.com/jame100101/arc/actions/runs/44799634424) 五项通过，已打开 1280×800 [两张原图](https://github.com/jame100101/arc/actions/runs/44799634424/artifacts/14660737888)：东桥蓝色涨水和中文预警、以及西桥成功结算入仓一份报告。过流撤销由后续日志验证，东桥成功路线不是这两张截图。泄洪渠仍为灰盒，当前小地图未接入；撤离门架的英文世界标识与结算文字略有视觉竞争，并非 UI 加了横带。

## 第六行动：山脊中继站 · 守线
- 第五行动实结算后解锁，第四处独立地点。走进中继区自动开始传输和遭遇，无需按键启动。两波分别 2/3 台原游戏侦察机器人，必须实际清除，并且留在平台完成 18 秒连续传输；走离平台会清掉传输时间，暂停冻结而非放行，清波与守时均不可互相替代。通过后仍要走到北侧出口并停留，才把首通中继记录存入仓库，并显示主线收尾。恢复旧档仅补入口。未把相同敌人两波冒称多个敌人类别。
- 此处沿用合适的原镜头、交互、控制与受击规则。地图仍处于早期美术，界面只在原位置增加任务与结算文本，没有改菜单、HUD 或背包布局。场景物理隔离测试 106 项、普通合成 WASD 通行 22 项；守点规则独立 20 项（Godot 4.6.3）。
- 云端完整源码使用固定 Godot 4.6.3，以实际前五关结算档从菜单选入。合成 WASD/E/5/LMB 和相机测试接口：未解锁 3、双波防守撤离 38、跨进程回读 3、中断重新部署 25、敌人实际击倒后失败并重试 26 项通过。成功测试用原步枪 10 次真实模拟射线击中并停机 5 台机器人；驻守满 18 秒、北口驻留，然后才确认一次结算。失败反例由游戏里的 15 次攻击扣到零，失败回执没奖励，重新部署进入新出击。不是实体鼠标/手柄或真机录像。
- 精确提交 `2075dec` 的完整资产 [44809196405](https://github.com/jame100101/arc/actions/runs/44809196405) 五项通过；1280×800 [两张原图](https://github.com/jame100101/arc/actions/runs/44809196405/artifacts/14663084667) 逐张已审，第一波两台机器人和任务文字可见，北侧撤离显示「战役主线完成 · 中继记录 ×1 已入库」。亮色背景的白字对比度偏弱，小地图明确未接入，测试中的失败重试属无窗口实测，不在这组图里。仍待正式地图/小地图、武器与敌人深度、装备/存档后续出击、关键动作、连续试玩录像和目标设备性能、首轮用时。六行动的可玩主线不等于完整产品验收。

## 山脊中继站 · 干扰源回收（可选高风险支线）
- 六关主线实际结算后才出现独立入口，可完全跳过，不改变主线成立条件。复用山脊地点，选支线不触发主线两波。固定干扰装置会提示蓄力并释放游戏脉冲，有实体碰撞、真实遮挡取消、独立冷却和既有伤害/格挡入口。行为与会巡逻追踪的侦察机器人不同，非简单换皮；仍为早期模型。
- 干扰存在时不能读取中继样本。通过既有武器击停装置、返回中继区按住交互键读取，再到北侧撤离；收集本身不发放长期奖励。首通保存「干扰源档案 ×1」，撤离重玩不重复发放，放弃不带出档案。旧有效主档只补入口。保留原 UI 控件和布局、原会话/存档边界、原 main 与 v0.0。
- 完整源码与 Godot 4.6.3 中，合成输入以真实前六关结算档正常进图：未解锁 3、主路线 52、重玩 35、放弃 29、真实受击失败与重试 30、跨进程回读 3，共 152 项通过。证实无样本提前入仓、干扰未停时长按无效、停机后短按仍无效、真正北侧撤离后首通仅一份、重玩零额外奖励。失败由原伤害经 11 次脉冲扣到零，不直接写血量或结算。隔离场景物理 17 项还验证了实体遮挡取消蓄力与命中去重。
- 精确提交 `7551545` 的完整资产 [44817029758](https://github.com/jame100101/arc/actions/runs/44817029758) 五项通过。[1280×800 两张原图](https://github.com/jame100101/arc/actions/runs/44817029758/artifacts/14670377049) 已打开核对，57 步捕获路线通过：第一张是干扰停机后下载样本，第二张确认真实撤离入仓一份。未捕获充能或躲掩体的连续画面，不是设备或正式模型验收。

## 场景小地图：泄洪渠与山脊
- 复用既有圆形小地图、共享场景 World3D 和正交相机、原图标、原 52 米视野及原尺寸位置。不另加地板、贴图或装饰。泄洪渠边界取真实两岸，任务标记随东西桥入口、中段、远岸和北门推进；山脊主线显示中继和北门，支线依次显示实际干扰装置、样本和北门，不混入主线目标。真实相机随玩家移动，远处标记保留原圆形裁剪。
- Godot 4.6.3 无窗口，地图、共享视图、坐标、缩放、隐藏及重复绑定独立烟测 20 项通过，其中旧训练场另对照 5 项一致。新增实际合成路线检查覆盖两岸、山脊守点和山脊支线。原 1280×800 捕获流程挂接小地图原始纹理与合成截图检测，完整资产 CI 和逐张画面审查待本提交结果，不等同于实体操纵、持续录像或硬件性能。
- 后续继续第三类敌人、远程武器的机制差异和实际装备出击循环。既有 UI 风格、main 与 v0.0 不变。
- 同源码组合的合成路线检查：泄洪渠西桥正常结算 36 项，东桥过流失效后重试 36 项，山脊主线 43 项（包含用 M 隐藏、重开仍只有一个小地图视口），山脊支线 55 项，共 170 项通过。原训练场真实场景数据回归另有 46 项通过。旧独立界面测试仍有两个既存失败，已在父版本复现：旧提示文案断言和头像避让断言，本提交不改相关布局。

### 小地图实渲染复验
- 精确提交 `4d4af63` 的完整资产 [44820121425](https://github.com/jame100101/arc/actions/runs/44820121425) 五项通过。[1280×800 原图](https://github.com/jame100101/arc/actions/runs/44820121425/artifacts/14671344716) 已核泄洪渠涨水、山脊守点、山脊支线采样和结算；对应三条捕获路线分别 40、51、62 项通过。结算隐藏小地图。能看到真实地形和目标点，地图外仍是原灰盒边界，不是连续录像或硬件验收。

## 第三种敌方行为：山脊移动巡检机
- 仅在可选干扰源回收出现。在固定短路径巡逻，不追击也不造成伤害；真实物理视线接触会停下并亮起蓄力灯环。遮挡、离开范围或受到命中能中断；持续警戒只请来一个现有侦察兵，不能重复召援。可绕开或击停，不改变主线守点，也不是完成采样、撤离或领取奖励的条件。独立低模早期模型，原 UI、任务凭据和存档 schema 不变。
- Godot 4.6.3 无窗口、实际菜单/场景与合成输入：遮挡 23、警戒与取消再出击 44、真实交互射击停机 25、绕开后正常采样撤离 37、原第六关 42，共 171 项通过；原支线常规成功和玩家阵亡重试分别 55、32 项通过。独立物理遮挡用测试专用挡板，不能算全部实景掩体走查。额外隔离行为 11 项验证巡逻、实际射线、命中去重和告警仅一次。
- 完整素材 CI 及 1280×800 蓄力截图待本提交复验，未做连续录像或设备实操。下一步优先把原步枪外的差异化武器接到真实装备、遭遇和撤离闭环，保留原动画与 HUD。

### 山脊巡检机实渲染复验
- 精确提交 `031f509` [44825568717](https://github.com/jame100101/arc/actions/runs/44825568717) 完整资产五项通过。[1280×800 原图](https://github.com/jame100101/arc/actions/runs/44825568717/artifacts/14675050866) 和对应 48 步日志已核，蓄力黄环可与后方静止干扰装置区分；模型仍属灰盒。不是完整巡逻、实体操作或硬件性能证据。

## 远程装备底层：原步枪身份与实时数据显示
- 步枪的稳定 ID、原名称、5 键、占格和操作说明集中定义；装备系统向现有 HUD 传真实装备 ID、弹药、备用和换弹进度，仍沿用紧凑武器栏。背包、任务提示和主手显示读取相同身份，未改界面尺寸、交换规则、步枪数值或外观、姿态与输入。此提交没有第二把远程武器，也没有永久装备存档。
- Godot 4.6.3 无窗口合成输入，父版与候选各 24 项通过，正常森林出击的日志 JSON 完全一致。真实拾取、背包选中界面、既有主手槽和原相机不变；从 24/96 打到 23/96，换弹到 24/95，再射击、收起和重装备仍 23/95，无重置补弹。原射击系统 40、过肩收枪逻辑 18 项在两版通过；候选背包 30 项通过。两个旧界面检查和四个旧武器中断检查在两版同样失败，本提交未宣称解决。布局仅坐标级对照，未做动作像素、连续录像或设备验收。
- 下一步把第一把差异化远程武器接入真实拾取、背包装备、实际命中及原任务回归。原步枪快照不等于两把武器之间切换或携带至下一次出击的验收。

## 第一把差异化远程武器：晨星脉冲器
- 只有山脊干扰源支线可正常走近按 E 拾取，从原背包装备或收起，占 2×3 格。新原创低模和独立图标，沿用原紧凑 HUD 的位置及进度条。按住左键蓄力后一发，提前松开取消，必须松手才能再开下一发；重用实际视线与枪口的遮挡判断。不会借装备切换补弹。脉冲器和步枪各自保有弹药，收起和再次选入不串数据。现有武器的 Key 5、外形和原动作仍保留。没有更改主线、任务奖励或永久存档。
- Godot 4.6.3 无窗口，使用真实前六关结算档和原菜单、合成 WASD/E/鼠标/背包：原支线含遮挡、弹药分离和实际结算 68 项通过；独立真正命中与装填 41 项通过，两个有效游戏命中关闭干扰装置，远程和近战序列独立，持左键跨过 R 装填无误发，弹药 3/15→5/13；第六关无支线拾取 12 项通过。另 16 项实游戏目标命中序列检查和训练步枪射击 40、装备 24、背包 30、收枪逻辑 18 项通过。旧错误边界见上节，不冒称全部旧测试通过。
- 等新的完整素材 CI 与 1280×800 玩中蓄力截图；模型接入既有握持点，尚未完成专属装填动画、人类/机械骨骼逐帧对照及连续验收。它是第二把可用远程武器，第三把、正式持久装备循环及目标机仍未完成。

### 晨星脉冲器实渲染复验
- 精确提交 `289a694` [44830411857](https://github.com/jame100101/arc/actions/runs/44830411857) 五项通过。核对 [1280×800 原图](https://github.com/jame100101/arc/actions/runs/44830411857/artifacts/14676062643) 与 74 步渲染路线日志：原 HUD 位置的蓄力状态、当前武器和 5/15 弹药一致。新模型仍是灰盒，未验双角色握持及专属装填。

## 第三把远程武器：折光扇
- 山脊干扰源支线可实际拾取并从原背包装备，不在第六关主线出现，不新增热键、奖励、保存字段或 HUD 布局。训练步枪按住重复射击，晨星要持续蓄力，折光扇则短距扇形、一次按下只触发一轮，松手才允许下一轮。各自保留弹药。一轮仅耗一格，整个扇区只用一个发射编号，每个可见目标最多命中一次；逐目标检查遮挡，与近战编号分离。使用新的原创灰盒外壳、同一握持系统；未冒称有正式新增动作。
- Godot 4.6.3 无窗口、真实关卡和合成输入：三武器同局与既有支线结算 88 项、真实双目标 42 项、原场景掩体拦截与暴露目标 50 项，共 180 项通过。额外原流程验证 93 项包含独立装填 1/9→3/7 与暂停免误触发；第六关原两波防守及撤离回归 43 项通过。真实遮挡用原场景物件及现有增援，不依赖测试生成的掩体；独立物理夹具与命中序号另有范围不同的证据。
- 等精确提交的完整素材 CI 与第三武器装备截图。目标设备、玩家时长、动作和完整战役录像仍未验。下一步做一件真实拾取物在正常成功撤退后持久入仓、下次从菜单重新出击可装备的闭环；不把只有任务记录或单局弹药状态称作已实现。

## 首件可跨出击装备：晨星脉冲器
- 在山脊干扰源支线按 E 实际拾取、装备或放回真实背包，成功撤离时仍实际持有才获得持久资格，和本次回执一同原子写入。只抓到装备不计奖励；战败、放弃和重复结算不发放。原档案仍只首通发一份；以前已领档案的旧存档可在正常后续撤离后单独取得装备，不臆造旧档补发。
- 用真正写出的存档在新进程从原菜单进入同一支线，真实背包发一件未装备晨星，成功发放后旧落点不再可拾取，用原背包选取。新出击弹药独立初始化 5/15；实际发射后 4/15，下次不是读回上局弹药。主线山脊与训练场不发放，未改存档结构、HUD/背包布局或原任务；原结算文字只在回执实际含装备时显示。占格不足时保留可拾取的原场景物件，不凭空装入。
- Godot 4.6.3 无窗口合成输入和已真实赚得的进度：首次回收 47、旧档后续回收 47、放弃 22、实际阵亡与重试 37、跨进程背包领用及再次部署 44、跨进程重玩不增发 47、主线与训练范围验证 11+7，共 262 项通过。受控存档服务另 42 项覆盖错误写入、原子回滚、重开已确认记录、重复回执与旧格式。该闭环仅覆盖一件装备和同一支线，未实现全地图自定义配装、普遍装备仓库或其他装备的持久化。

### 确认已写、结算写失败后重启
- 受控隔离条件、真实支线输入和正常进程退出：最终写入受阻时，主存档保留已确认撤离、实际拾取证据与原出击 ID，未提前写入新奖励。解除测试故障后从普通入口启动新进程，无需点重试，原出击只补写一次；实际再次进入支线，原背包发一件、不能再从旧位置拿第二件。两进程分别 44 和 23 项通过。不是强制断电测试。

## 折光扇持握外观朝向与独立渲染探针
- 上一提交的 1280×800 原始装备画面显示发射组件伸向肩背。对照原模型挂点，确认现有适配器的枪口在本地 +Z，而折光扇发射组件原放在 −Z。只修正手持外壳在固定挂点中的朝向；地面拾取外观、物理、射线、装填、控制、姿态解算和 UI 都不改。待新原图复验；不等于双角色动作正式验收。
- 首轮松林连续录制的 720p 探针已通过，完整路线到场景就绪后达到 170 秒墙钟超时，无可交付 MP4。这次只在私有云端、验证实际前六关后，用带时间和帧计数的正常 Ridge 渲染探针采样两张实图，分开看物理/进程/绘制；不用 Movie Maker，不重复旧重负载录制。探针不达标不会被当作影片或性能通过。

## 玩家自选出击装备：山脊支线
- 已实际回收晨星的玩家，选择山脊干扰源支线时才看到一项沿用旧按钮样式的装备准备选择。默认「基础」，另可明确选择「携带晨星脉冲器」。没有改原控制的位置、风格、导航、背包或 HUD，也没有向不合资格场景增加入口。仓库资格与本次选择分开：基础保留原地拾取，携带才发一件收起的实际装备且原地不能重复拾取。
- 正常开始时重新验证任务与资格，把稳定选择和真实出击一起保存。取消、加载失败、离开地图上下文清掉未提交选择；同局重新部署保留已提交选项但开启新局，回主菜单默认基础。旧存档和未知值不自动携带，无存档版本增量、无通用装备系统或持久弹药。
- Godot 4.6.3 无窗口合成输入：独立实际基础 25、鼠标 30、焦点键盘 28、无装备资格隐藏 16、加载取消 21、离开/返回选择 20、旧确认存档启动 21、未知存档值拒发 21，共 182 项通过。菜单离开支线后的原导航与位置样本对父版本一致。旧任务、原支线领取/重玩和 50 项服务检查另验。完整素材 CI、条件菜单实渲染和实体设备仍未验收。

### 出击装备画面复验与长任务名越界
- 精确提交 `6a7de89` 完整素材 [44840475901](https://github.com/jame100101/arc/actions/runs/44840475901) 五项通过。1280×800「基础」和「携带晨星」两张原图已核，实际赚取路线 48 项、菜单到实际装入 32 项通过。两张图也暴露原有缺陷：在新入口之前的版本也会被长标题撑大，开始按钮压住摘要，任务行挤到上一项箭头。
- 只限制这两个现有按钮的文字宽度，保留原布局、字号、颜色、焦点和已验证的实际入口；完整标题仍在现有摘要、预览和提示中。Godot 4.6.3 无窗口合成输入，1280×720、1280×800、1920×1080、2560×1440 共八组「基础／携带」碰撞检查均为零重叠。修后 1280×800 图、全尺寸视觉端到端验收及设备待验证。

## 山脊中继和维修棚外观细化
- 只增补原山脊场景中两处近景设施的外观几何：中继外壳、散热口与紧固件，维修棚侧门、护板与通风部件。保留色调、灯光、原碰撞和交互，以及 HUD、地图入口和武器。使用原材料，无新外部资源。
- Godot 4.6.3 无窗口合成输入：原山脊主线两波防守和北侧撤离 43 项，支线对照父版 66 项、候选 120 项。82 条静态碰撞记录、遮挡射线、通路和小地图签名在两版本一致，62 条共有玩法记录一致。这不是像素或帧率验证。
- 限定的 1280×800 同机位实渲染比较只使用真实跑完第六关的存档副本；CI 失败独立保留，不能代替原关卡验证。实际检查生成的四张图以后再确认表现；尚无连续录屏或设备验收。

### 山脊同机位图与过肩收枪逻辑回归
- `f5f35a8` [完整素材 CI 44843790962](https://github.com/jame100101/arc/actions/runs/44843790962) 五项通过。核对 [1280×800 原图与日志](https://github.com/jame100101/arc/actions/runs/44843790962/artifacts/14681803417)：基础与携带两态的长标题不再遮住摘要和箭头；山脊中继和维修棚同机位前后清楚可见，原 82 条静态碰撞签名一致。画面仍属云端软件渲染；未证明完整地图美术或真实硬件。
- 同源版本官方 Godot 4.6.3 无窗口实际菜单与合成输入：进入松林第一任务，拾取步枪，分别从腰射与瞄准状态完成 F 抬臂过肩动作，再正常步行约 1.65 米。22 项通过；35 个最终骨骼帧中枪仍对齐背挂点。另一个采样阶段的约 46 mm 不是最终渲染位姿。未据此修改动作，也未通过当前模型的手部、枪带和穿模画面验收。
- 一次独立的 640×360／20 FPS 归一化短片诊断只在私有开发的明确请求提交尝试：真实进图、行走、拾枪、背包、关闭后继续移动，每帧从普通游戏画面取样，严格墙钟和记录上限，失败不重试。这个诊断不等于完整连续战役、实时 20 FPS、硬件或视听验收。
- 提交 `03c7d94` [CI 44848307625](https://github.com/jame100101/arc/actions/runs/44848307625) 的常规五项通过。单列 [短片诊断产物](https://github.com/jame100101/arc/actions/runs/44848307625/artifacts/14684821371) 只有未验证标记，日志在录制脚本进入前即退出，没有渲染过程或 MP4，不能判断该路线的录制性能。本诊断不原样重试。

## Depot 北侧调度台外观
- 只改货运站场景原调度台的台面和外观，增加显示器边框、独立键帽和接缝，使用已有材质。原通电状态灯、交互点、提示、灯光、34 条静态碰撞和仓库结算不变。
- 官方 Godot 4.6.3 无窗口，前三关从干净存档实得结果分别 25／33／42 项。复用该 M3 存档隔离测试，改前与改后均 35 项通过，结果逐字节一致，验证上电、门、派送、撤离和唯一入仓清单；不是实机或连续录屏。
- 待现提交的私有 1280×800 同机位观察，通过才确认模型细节和两种实际状态灯的可读性。原路线验证独立保留。

### 录像前置检查与原过肩动作像素验证
- 上一次短片候选退出在录制之前，未留下精确失败项。仅本次明确触发将先分别验证已真实获得的同版本 M6 存档、两个编解码工具版本、libx264 和六帧短样本完整解码。仅私有 GitHub 托管 Ubuntu 作业缺依赖时使用已签名的 Ubuntu 软件源安装并记录版本；保留原时间、帧数和同源限制。未通过不冒称完成，不原样重试。
- 独立 1280×720 软件渲染验收取腰射和瞄准两种原有过肩收枪各四个时刻。无窗口实际合成路线 32 项和八个分段意图已通过；本轮才尝试取实际像素，仍需看图。该验证不改动作、不替换骨骼、不用旧演示动作代替实际收枪，也不是连续慢放、完整战役或设备验收。
- 调度台源提交 `853fb55` [CI 44849505699](https://github.com/jame100101/arc/actions/runs/44849505699) 常规五项通过；独立同机位对照未通过。基线已成功走到调度台、打开原路和读取原交互，观察相机把状态灯投到 1280 像素画幅以外，脚本拒绝并未留图。这是取证机位问题，未观察到生产交互退化，不把常规绿灯称为画面对照通过。
- `1007fb0` 的 [720p 产物](https://github.com/jame100101/arc/actions/runs/44852556059/artifacts/14685359786) 已实际打开：腰射原镜头四张完整；瞄准仅持枪、抬枪两张，未留下后段原图，独立检查未通过。不据静帧声称全程无穿模。
- 同提交的 [短片日志](https://github.com/jame100101/arc/actions/runs/44852556059/artifacts/14686481412) 确认同作业存档与依赖预检通过，安装前两个工具确实不存在。实际 Mesa 游戏走进山脊支线、用 E 拾枪、开关背包并再次迈步，已写 200 个邻接原始帧后触及硬上限，未通过最终路线、无 MP4。不到 20 秒的软件渲染诊断不作实时机器表现，不原样重复。

## 持久主线结局提示
- 仅当已提交存档包含六个指定主线任务的通关记录，原有菜单状态行才显示「主线 6/6 已完成」。正常回菜单、重开和之后的支线失败都保留这个事实；空档、只通五关、打开或只解锁不冒称完成。保留最近一次结果，存档恢复提示优先。无新增控件、位置变化、存档字段或奖励。
- 官方 Godot 4.6.3 无窗口实际路线 166 项通过：从实得 M5 存档正常完成第六关并返回、另进程回读、实遇干扰源支线失败再复查，以及空档、备份恢复、未完成收尾和原装备取消。原状态文字宽度实测最长 324/540 px；不是多分辨率像素验收。CI 将复用本次真实六关存档核对完整与失败回读。

### 限定补拍：瞄准收枪与调度台
- 只补原镜头瞄准收枪缺失的「枪过肩至背后」「松手入挂」两张。正常松林入场，拾枪、装备、瞄准、触发原 F 动作；不再重新拍已交的六张，不延长原 75 秒。Godot 4.6.3 无窗口实际验证 21 项通过，真实图片待同提交结果。它不是上一轮连续八帧，更不是完整慢放或穿模验收。
- 调度台旧取证实际先卡在错误的材质检查：未发送时是原造型自带的灰色非发光材质，不应要求运行时覆盖；真实发送后才出现绿色发光覆盖。旧相机还记录了未稳定的画幅外坐标。仅改取证脚本，等观察机位稳定后对照真实材质和画幅，基线与候选真实路线各 26 项通过，日志完全一致。等四张实图核灯、遮挡与外形，不改游戏或交互。

### Settlement continuity: confirmed successor hint

The existing debrief footer now identifies the newly unlocked route after a
persisted main-mission first clear. M5 points to Ridge Defense; M6 labels
Ridge Signal Recovery as optional. The hint is withheld when the save fails
and appears only after a successful ordinary Retry Save. Failed sorties,
rewardless replays and unknown or stale unlocks do not suggest a route.
No layout, navigation, default selection, rewards, or save format changed.
Godot 4.6.3 headless with normal scene/menu actions and synthetic inputs:
M5 crossing and extraction (39), M6 defense/extraction with isolated actual
final-write failure and recovery (52), actual optional defeat (35), and
rewardless optional replay (40); 166 checks passed. Native presentation and
separate M1–M4 hint routes were not visually or directly accepted here.

The preceding exact `2305a32` evidence run passed all five standard jobs.
Two 1280x720 ADS originals were received and visually reviewed: over the
shoulder and released into the mount. This is a separate take from earlier
stills; hands/strap are partially hidden and continuous motion is unverified.
The Depot baseline and new console were compared at both interaction states
in four original 1280x800 captures. Gray idle and green sent, plus updated
extraction guidance, are visible in both. The added trim, bezel, keys and
vents are visible in the updated model. Both are Godot/Mesa cloud renders,
not target-system timing or video.

### Depot: the minimap follows the active objective
- The existing minimap now identifies only the currently actionable Depot
  objective: power, then dispatch when the gate is physically raised, then
  extraction after successfully sending the manifest. The raising interval
  and settled/failed results show no stale marker; the original status text
  still describes the gate. Existing marker art, coordinates, map geometry,
  objective and save code are untouched.
- Godot 4.6.3 headless with actual normal route from a legitimately earned
  same M3 save: 38 baseline checks identify early/stale markers. Candidate
  49 normal route checks include real extraction and normal next Floodway
  deployment; 23 physical restart and 14 controlled terminal-state checks
  pass separately. No native comparison or natural Depot combat is implied.

### Native settlement proof and bounded recording limit
- Exact 463c9f6 compact evidence contains actual M4, M5 and M6 1280x800
  settlement PNGs. All three show the new hints in the existing layout; M6
  explicitly says optional. These are cloud render stills, not full motion.
- The separate post-ready capture for the same commit preflighted codec and
  real earned save, selected and started Ridge, then hit the 8-second
  no-progress guard before ready or recording. No video exists for that
  attempt. This differs from the previous attempt's 200-frame hard cap.

### Ridge map selection preview
- The two Ridge cards now share a single 960x480 preview captured from the
  exact authored Ridge scene in private Godot 4.6.3 CI, with only the HUD
  hidden for capture. It is an authentic current graybox view, not new map
  art or normal flythrough footage. Tower, relay, and shed are visible.
- Normal front menu synthetic clicks with a genuine six-clear profile:
  baseline and candidate each 19 checks pass, with the only differences the
  matching previews for the main/optional cards. Both load the same texture,
  keep their original launch IDs and authored caption, and suppress the
  existing missing-image placeholder. No other map or menu design changed.
- Isolated Linux pack contents and independent path/dimension read passed.
  This is not launch verification of the actual standalone executable.
  Normal-menu rendered composition and other platforms remain unverified.

### Ridge extraction interruption and full dwell
- Exact packaged game: `3f2473abb5839b0943f782c55782345aeacfd53d`, Godot 4.6.3 PCK SHA-256
  `76d3e811c4d0f422ef7700c04c123de6cbe55f9221a311d9c6f6525fb0757860`.
  Ordinary menu, rifle, waves and exit in the Linux cloud's headless mode with
  synthetic input. The isolated seed contains five previously earned receipts.
- After actual defense, the first grounded exit step started at one 60 Hz tick.
  Walking out at 35% immediately reset the timer with no payout. Re-entry counted
  a fresh 181 ticks (~3 seconds), paid one record and preserved all five prior
  receipts. The no-source pack suite passed 50 checks. The retained source
  runner's `--mode=dwell` watches the live state signal, with no mission logic
  changes. This is not a video, human control session or native OS acceptance.

### Ridge extraction pause and resume
- At 35.56% of the north exit countdown, Escape opened the actual pause
  menu. Over 200 engine physics ticks, the progress and unpaid save
  snapshot stayed unchanged. Clicking the visible Resume button restored
  control in the same sortie. Only the remaining 117 normal dwell ticks
  settled it, with one reward; a separate process read back the result.
- Retained as `--mode=dwell-pause`. Source 43/43 at the `0ab116e` base,
  pack-only 44/44 on the same `3f2473a` resource pack above, and pack
  readback 4/4. These are headless synthetic-input checks; production
  logic, native platforms, physical controllers and visual evidence
  are unchanged.

### Floodway route guidance follows the water phase
- East-side players no longer get pointed to a closed east entry. During
  rising or high water, both the world waypoint and minimap recommend the
  west bridge if no crossing is in progress. An east crossing already
  underway can still finish during the rising phase; the east waypoint
  returns on dry ground. The bridge rules, positions, UI style and save
  logic are unchanged.
- In Godot 4.6.3 headless, ordinary menu and movement from an earned
  four-clear profile reproduced the old east highlight after a wet
  interruption. The regression checks both pointers, active east in the
  rising phase, interrupted east without payout, and normal crossings on
  both routes. Physical controls and native rendering were not tested.

### Character selection reports the result of a retry
- A failed character save still leaves the existing selection and appearance
  unchanged, with the existing retry message. After a successful save, or
  reselecting the already saved character, that stale message now yields to
  the proper campaign status. Other messages, layout and save format are unchanged.
- Godot 4.6.3 headless, actual menu buttons with synthetic clicks and isolated
  save-file obstruction: old source failed two checks (retry and reselect).
  Fixed source passed both recovery fixtures (13/13 each), a separate new
  process read back the character and unpaid receipt for each (3/3 each),
  and original backup/interruption recovery suites passed (21/21 each).
  Native rendering and physical input were not tested.

### Depot extraction interrupted by leaving to the menu
- Started with a profile earned through the first three missions. Normal
  Depot controls opened the physical gate and sent the dispatch. At 49.4%
  of exit dwell, Escape and Return to Main Menu recorded an unpaid abandon,
  with Floodway still locked.
- A fresh process read the same abandoned attempt and deployed a new Depot
  sortie, with the physical gate locked and no carryover of either objective
  or exit progress. Normal completion awarded one manifest and unlocked
  Floodway. Another process read the five receipts without changing the save;
  all first three receipts and the abandoned Depot receipt were preserved.
- Retained in `test_depot_input.gd` as `dwell-return`, `dwell-fresh-retry`
  and `dwell-read`: 35, 38 and 4 checks passed in Godot 4.6.3 headless with
  synthetic input. Original Depot and pause-redeploy modes passed 35 and 20.
  No gameplay or layout changes. Native rendering and physical controls were not tested.

### Backpack footer follows the live mission
- Relay recovery shows the actual record count, and the optical survey
  shows the recorded station count. Depot, Floodway and both Ridge roles
  use their existing objective detail instead of interpreting mission
  progress as battery power. The first recovery mission and training
  still show their actual supplies and battery, while a standalone
  or not-yet-bound backpack does not invent a mission.
- On the previous source, actual Tab/synthetic-input route regressions reproduced
  six misleading footer states (M2 before/after a real pickup, M3 at
  zero/one/two observations and M5 after a real crossing). On this
  source, the M2/M3/M5 suites passed 37/43/38; the footer copy matrix
  and inventory regressions passed 21/25. Both open/close transitions
  and exact resulting save bytes match the old runs. Rendered pixels
  and native controls were not tested.
- Only the footer text changes. The existing text width, layout,
  health/stamina, weapon feedback, grid contents and controls are kept.

### Picked-up mission items keep their identity in the backpack
- On the second mission, the record collected after bringing the relay online
  had the correct name in its details, but its grid card called it “物资 B.”
  The record and both ordinary supply crates also inherited the battery's
  consumption instruction. The card and its drag preview now use the picked-up
  record's name; only the actual battery explains that the power console uses
  it up. The existing crate abbreviations, geometry, colors and controls stay.
- Godot 4.6.3 headless, normal menu, WASD/E pickups, Tab and real grid controls
  with synthetic clicks: previous source showed four misleading card/details
  states and one outdated battery wording check. Fixed M1/M2 routes passed
  34/40, a fresh M2 process read back both rewards (3), and the existing backpack
  footer matrix passed 21. Run the item checks with `--check-field-items` in
  `test_normal_sortie.gd --mode=success` and
  `test_pine_relay_input.gd --mode=relay` (M2 needs a cleared M1 profile).
  Both final profiles match old-source runs byte for byte. No pixels, physical
  input, new model or reward/save changes were tested or claimed.

### Pine extraction does not count a jump on the final tick
- Before the fix, starting a genuine jump on the last extraction tick could
  grant a reward while the player was already airborne. At the low part of the
  jump the capsule still fit inside the old exit bounds. Checking floor contact
  from the mission root alone was insufficient: its physics callback ran before
  the player's movement and still read the previous tick.
- The Pine maps now evaluate extraction after player movement, require floor
  contact as well as the original bounds, and restart the same four-second dwell
  after landing. No change to the three mission routes, input, physics settings,
  payouts, save format or UI layout; training and the other maps are untouched.
- Godot 4.6.3 headless: the normal M1 route plus synthetic Space input at the
  final tick reproduced the premature settlement on the old build. The fixed
  route verifies no airborne progress, no reward before a fresh dwell, and a
  single normal reward after landing. Run `test_normal_sortie.gd --mode=grounded`.
  Ordinary M1/M2/M3 routes and a new-process M1 readback also passed. No rendered
  pixels, physical controls, native devices or exports were tested.

### Later exits use current-tick ground contact too
- Depot, Floodway and Ridge already required ground contact, but sampled it
  before player movement. Genuine last-tick jumps in normal M4, M5 west, and M6
  main routes all reached the air and erroneously got paid on the old source.
- These three maps now leave their objective/input updates in place and check
  the exit after the player's physics update. The existing bounds, uninterrupted
  three-second timer, input and mission requirements, payout, and UI stay.
  The Ridge optional route shares this exit code. Pine and training are untouched.
- Reproduce through the ordinary menu and inputs via `--mode=grounded` with
  `test_depot_input.gd`, `test_floodway_input.gd` (west), and
  `test_ridge_input.gd`, using isolated profiles with the preceding missions
  cleared. Godot 4.6.3 headless synthetic input is not a native/pixel acceptance
  or a packaged build.

### Retry a temporarily unavailable campaign profile from the menu
- A profile repaired while the menu was open previously left the campaign
  unavailable until the player reopened the menu or restarted the game.
  In that failure state only, the first existing character button becomes
  “重试读取档案”. It reruns the existing validated profile startup and restores
  the full menu from the actual profile. It never changes character or starts a
  mission itself. While an already-canceled training load drains, the old menu
  remains responsible for it; it is not replaced until that background request
  finishes. No new controls, UI layout, save format or lock behavior.
- Godot 4.6.3 Linux headless and real menu controls with synthetic input: the
  old menu stayed locked after restoring a genuine cleared-M1 file (one failed
  check). After the change, a failed retry leaves corrupt bytes alone; restoring
  the exact profile reopens M2, and a normal click can deploy M2 (17 checks,
  including training launch and cancel). A distinct transient write obstruction
  on an already active M1 recovers once as abandoned, unpaid (9 checks).
  Existing character-write retry and recovery regressions passed 13/21.
  No native controls, rendered pixels or exports were tested.

### Pine interaction tells players when a held button needs a new press
- Starting a hold outside the M2 relay's reach or returning after breaking
  a hold correctly required a new press, but the existing prompt still
  looked ready to continue the current hold. Pine now supplies the existing
  release/repress cue when a held interaction has no claim on the current
  target. An in-progress hold or contact-timed pickup retains its behavior;
  M3 optical aim uses its own release state. Input rules, layout and saving
  are unchanged.
- On the live M2 route, both misleading states reproduced at zero progress
  (old 38/40). Fixed synthetic keyboard E and controller X routes passed
  40 each, including no remote activation, uninterrupted legitimate hold,
  steps out of and back into reach, a normal new press and settlement.
  Ordinary M1 and M3 passed 25/37. Final profiles match the corresponding
  old runs byte-for-byte. Godot 4.6.3 Linux headless; no physical gamepad,
  rendered HUD pixels or platform build claimed.

### A blocked redeploy leaves the original sortie playable
- Previously the pause menu wrote the old sortie's abandoned receipt first.
  If the separate replacement write failed, the player lost the original
  run and was left at its settlement screen without a new sortie.
- Replacing a live, unconfirmed sortie now saves its unpaid abandon and the
  new clean active sortie together in one generation, then resets the map.
  On a failed write, the existing pause menu explains the failure in its
  existing line; the player can resume the old run or retry from the same
  button. Confirmed settlements and stale IDs are rejected by this new path;
  normal return, failure, payout, loadout entitlement and save format stay.
- Godot 4.6.3 Linux headless: after an actual M1 pickup, a fixture blocked
  only the attempted replacement write at the real filesystem boundary.
  The previous source lost the active sortie (12/13). The repaired route
  retains both file hashes and cargo, resumes via the ordinary button, then
  restarts with one unpaid receipt and a new active ID (20 checks).
  Original M1 success, Depot/Floodway/Ridge redeploy, both Ridge loadouts,
  and existing service recovery were also exercised. No GPU/pixel, physical
  controls or native exports. This is not a multi-process profile lock.

### Ridge defeat, blocked receipt, retry, and a successful second sortie
- From the five input-earned prerequisite clears, real Ridge scouts landed
  15 attacks and reduced the player to zero health. The test blocked only
  the failure receipt at the real save-file boundary. The game stayed in
  the terminal debrief, offered Retry Save and did not change either file
  checksum or grant a reward before that click.
- The ordinary Retry Save click produced one unpaid failure receipt; the
  ordinary Return and Start buttons entered a distinct sortie with health,
  actors and timer reset. The player used the existing rifle pickup and
  inputs to clear five actual scouts, hold the relay and then the north
  exit. The first reward belonged to the new extracted sortie, not to the
  failed one. A fresh process read both unchanged and did not rewrite them.
- Retained in `test_ridge_input.gd` as `--mode=failure-save-clear` and
  `--mode=failure-save-read`. Godot 4.6.3 Linux headless: 62 and 4 checks
  passed, with the ordinary readback mode 3/3. Synthetic controls use the
  established camera test seam; only the isolated write failure was injected.
  No production code, UI, native execution, videos, or exports changed.

### Same-process handoff from Floodway to Ridge
- The existing earned-save chain covers all six main missions across processes; this narrower source test starts from the actual M1–M4 clear profile and covers the missing live M5→M6 handoff. In one Godot process, ordinary inputs clear the Floodway west crossing, return through the actual settlement button, select the unlocked Ridge defense through the campaign carousel and launch from the same menu. Browsing preserves exact settlement bytes; the new active `sortie-6` advances generation 26→27 without a duplicate reward or lost receipt. The real grounded Ridge player is controllable.
- Cloud Linux Godot 4.6.3, headless synthetic controls: `tests/test_floodway_debrief_successor.gd -- --mode=ridge-handoff` 48/48. With the same isolated profile in a fresh process, `--mode=ridge-handoff-read` 3/3 confirms M5 remains paid once and the interrupted M6 alone recovers as unpaid abandonment. The original settlement-only route also remains green (39/39). No game code, UI or release changes. This does not complete M6 in the same run, the unbroken six-mission chain, or physical-input/visual acceptance.

### Floodway and Ridge first clears in one running game
- Starting with an isolated, previously earned M1–M4 profile, `tests/test_floodway_debrief_successor.gd -- --mode=ridge-clear` now continues through M5 West settlement, actual menu Return and Ridge deployment into an actual two-wave M6 defense. Ordinary pickup/equip/fire input and the existing simulated camera seam produced ten hits on five scouts. After 18 seconds on the relay, the real grounded north exit triggers settlement. All five predecessor receipts survive unchanged; the sixth receipt pays once, optional Ridge Signal unlocks, and Return leaves the saved bytes intact.
- In a fresh process with the same profile, `--mode=ridge-clear-read` checks six unique paid receipts, no active sortie, optional unlock, and no idle menu writes. The existing interrupted handoff still checks unpaid M6 recovery. These are Godot 4.6.3 Linux source checks with synthetic inputs. M1–M4 were not played in this same process; UI visuals, physical control and release packages were not tested or changed.

### Blank-profile Pine Recovery → Relay in one running game
- `tests/test_pine_first_two.gd -- --mode=first-two` starts the configured front menu with neither primary nor backup save. Using the existing synthetic-input helpers, it completes M1 inventory, console and extraction, clicks real Return and chooses the newly unlocked M2, then re-enters a fresh instance of the same Pine scene. It completes the distinct relay activation, cache recovery and camp extraction without skipping the missing-cache checkpoint. Both settlement Returns preserve the actual save bytes and the first receipt is unchanged by the second operation.
- Exact Godot 4.6.3 Linux headless source acceptance: 64/64. Restart against the same isolated profile with `--mode=first-two-read`: 4/4, exactly two paid receipts, M3 unlocked, no active sortie and no idle rewrite. No seeding, progression mutation, forced outcome, game code or UI changes. Same-process M3/M4 bridge, full six continuous, native controls and video remain open.

### Three Pine missions from blank save in one process
- `tests/test_pine_first_three.gd -- --mode=first-three` plays Recovery, Relay and Survey in the same process and isolated profile. After actual M2 Return, normal carousel selection and Start load a separate third sortie without mutating the earlier receipts. North exit alone cannot settle; interrupted optical focus does not record a station. Both observations and real north-exit dwell award one survey report. Actual Return preserves all three receipts and exact saved bytes; Depot unlocks.
- Godot 4.6.3 Linux source with synthetic WASD/E/RMB and the existing camera seam: 105/105. Same-profile fresh runtime `--mode=first-three-read`: 4/4, no idle writes. Shared survey helper retains the independent synthetic LOS-blocker test (42/42); that diagnostic obstacle did not appear in the blank-profile run. No production code/UI changes or save seeding. M4 onward in this same process, physical controls, graphics and release remain unverified.

### First four missions from blank save in one process
- `tests/test_campaign_first_four.gd -- --mode=first-four` takes the same blank profile through M1–M3 and uses the actual debrief Return, menu carousel and Start for the distinct Depot scene. The physical gate stops input before power; a short hold fails, a sustained hold raises it, and the north exit still does not settle before dispatch. A jump on the last dwell tick prevents payment and requires a new grounded dwell. The resulting fourth receipt pays one manifest, leaves the prior three receipts unchanged and unlocks Floodway. Actual Return preserves the exact saved bytes.
- Godot 4.6.3 Linux normal source with synthetic inputs and the existing M3 camera seam: 151/151. Fresh process `--mode=first-four-read` on the same profile: 4/4, no idle writes. Existing Depot in-place redeploy (20/20) and unpaid leave during dwell (35/35) remain green after moving reusable helpers. No production, UI, or packaging changes. M5 and M6 have separately passed as one live pair; joining them after this blank-save four, native play, and release verification still remain.

### Blank profile through all six main missions in one process
- `tests/test_campaign_main_six.gd -- --mode=main-six` opens the configured game menu with no primary or backup save. In the same running process and profile, normal menus and settlement Returns join all six main routes. M5 crosses the west high bridge through actual flood flow and dwells at the north exit. M6 picks up and equips the original rifle, stops two waves with ten real simulated hits on five scouts, completes 18 seconds of relay defense, and leaves through the grounded north exit. No tests write campaign data, warp position, inject a save, or set completion directly.
- Official Godot 4.6.3 Linux headless source acceptance (synthetic mouse/keyboard and CameraRig aim seam): 224/224, six unique paid receipts with one reward each, no active sortie; actual menu displays main completion and exposes the optional Ridge Signal entry. `--mode=main-six-read` on the same profile in a fresh process: 5/5 with no idle save change. Shared-route regressions: east crossing 42/42, interrupted M6 handoff 48/48 and same-profile recovery 3/3. Optional deployment/clear is not part of this run; this is not visual or physical-input acceptance, a human runtime estimate, continuous video, or packaged platform verification.

### Blank profile through the six main missions and optional Ridge Signal
- `tests/test_campaign_main_and_signal.gd -- --mode=main-and-signal` plays six main clears and selects the seventh, optional Ridge Signal operation via actual Return/carousel/Start without restarting the game or seeding a save. Entering the north exit early does not settle; the live jammer both blocks the scanner and deals actual damage. Rifle hits disable it, a short scan does not record, and the full scan still awards nothing until the grounded north-exit dwell. The original six receipts remain identical; the seventh pays one signal archive, no unearned weapon. The real menu retains its six-main completion and the exact saved bytes.
- Godot 4.6.3 Linux headless source with synthetic controls/CameraRig seam: 289/289. Same isolated profile restarted with `--mode=main-and-signal-read`: 5/5 and no idle writes. Separate shared-route checks: first optional clear 56/56 and replay 39/39, with zero additional archive or weapon payout on the latter. No production/UI/assets or packaging changes; not native input, visual quality, continuous video, or human duration evidence.

### Pine Survey minimap shows the currently actionable objective
- In the ordinary M3 route, the generic Pine map previously displayed the north exit before and after the first scan, never showed either optical station, and kept the exit marker after settlement. The survey now supplies the same nearest/currently surveyed outstanding station chosen by the existing world-locator logic, followed by the exit only after both records. Completion clears the outstanding marker. M1/M2 retain their existing fallback; no marker artwork, dimensions, minimap layout, active-ring styling, mission gates or rewards changed.
- Exact Godot 4.6.3 Linux source, real route with synthetic controls and the existing CameraRig seam: four marker-contract assertions reproduced on the old version, then all 41 passed. Verification checked marker identity, position/projection, active state, and normal optical/extraction rules; final old and fixed profiles are byte-identical. This is data/logic evidence, not a rendered comparison. The three sketch replacements for preview-derived marker art were not adopted; actual visual and artwork-rights closure remains open.

### Pine Relay minimap follows relay → record → camp
- The generic Pine map previously advertised the locked cache and camp from spawn alongside the relay, then retained the camp before record pickup and after settlement. Mission 2 now provides only the actionable relay, then the record, then the camp when extraction is actually available; settlement clears it. The map already did not provide optional equipment icons in this scenario; no such marker source was removed. The M1 fallback, M3 provider, projection, artwork, active ring and input/gating rules remain unchanged.
- On the ordinary synthetic-input route in Godot 4.6.3 Linux headless, the old game failed seven marker assertions across those four states; all 40 passed after the change, including early-camp and early-record denial. Old/fixed final saves are byte-identical. M1 and M3 focused route regressions passed. These results concern the emitted map data and projection only, not sprite overlap, pixels, native input or packages.

### Depot controls explain when a fresh press is required
- A hold started out of reach, or interrupted by leaving either the power or dispatch control, never acquired that control on return. The old HUD nevertheless reported it ready at zero progress. Depot now supplies the existing release/repress hint when an unowned held input is still down at an otherwise usable control. A fresh valid hold still progresses. Input gates, interaction durations, artwork, layout, world and settlement are unchanged.
- Exact Godot 4.6.3 Linux headless with synthetic keyboard/mouse: four wrong cue states reproduced on the ordinary Depot route, then 55/55 passed, including power/dispatch/extraction and no persistence on interrupted holds. The old/fixed final profiles are byte-identical. Redeploy 20/20 and same-profile fresh-process readback 3/3 also passed. This verifies HUD state, not rendered pixels or physical controls.

### Ridge Signal scanner explains when a fresh press is required
- After the jammer is disabled, a held interaction started beyond scanner range or interrupted by leaving cannot start or resume the scan on return. The old HUD claimed ready at zero progress. The scanner now publishes the existing release/repress cue for that held, unowned input. A valid fresh hold still progresses, and the scan and extraction gates, timing, pickups and main defense are unchanged.
- Official Godot 4.6.3 Linux headless with synthetic movement, keyboard/mouse and the existing CameraRig aim seam. Two false ready cues reproduced on the actual optional first-clear route; fixed 70/70. Interrupted input did not write progress or reward. Old/fixed save bytes match, and fresh readback, optional replay without a second payout, and main Ridge defense remained green. No rendered, device or package claims.

### Recovered Pulse survives a failed in-place redeploy
- Test-only acceptance at production base `2278f35`: earned the Pulse by physical pickup and optional extraction through the real menu and route (48/48), then resumed that isolated profile, selected Carry, equipped via the backpack, and fired one charge (4/15). Blocking only the isolated profile’s temporary write during the actual pause-menu Redeploy returns the write error, leaves both save files byte-identical and preserves the same active sortie, weapon and ammo after actual Resume. Removing the obstruction and retrying records one unpaid abandonment, preserves all prior receipts and stash, and issues exactly one new stowed Pulse with no collectible duplicate; real equip shows fresh 5/15.
- Godot 4.6.3 Linux headless, synthetic keyboard/mouse and existing CameraRig aim seam: 45/45 for the redeployment case. Run `tests/test_ridge_pulse_atomic_redeploy.gd -- --mode=issue` with an isolated profile that earned Pulse in `tests/test_durable_pulse.gd -- --mode=recover` (starting from an ordinarily earned six-main-clear profile). No production changes, rendered verification, native-device tests or packaging claims. Local evidence manifest SHA-256 `14ff715b4377deed2513caf7af670feafe212b8e679e9fdcbf4401d513bddfaf`.

### Three ranged weapons: pause during an inventory switch
- The ordinary Ridge Signal route now checks a queued rifle → Pulse switch from the actual backpack while the existing Pause/settings screen interrupts the stow. The live camera invert setting is toggled and restored through the UI. While paused, the switch timer, original ammo/HUD and campaign bytes remain unchanged. On resume the switch completes once at Pulse 5/15; a fire button held across the boundary neither charges nor fires. Fresh input works, the three weapons retain their individual ammo across subsequent switches, and normal optional extraction saves the earned rewards.
- Retained as an end-to-end source regression for an uncovered interruption case, not a reported or patched production defect. Godot 4.6.3 Linux headless with synthetic controls and CameraRig aiming seam; no rendered, native device or packaging claims.

### Fixed 30/60 FPS melee continuity recheck
- Exact development base `74675b95c521b9f7316737206a2868e9de296828`, official Godot 4.6.3 Linux headless; unchanged `tests/test_retained_melee_combo.gd` with `--fixed-fps 30` and `--fixed-fps 60`, both with the fixture's 60 Hz physics. At 30 FPS, 99/105: six fixed adjacent-pose distance limits failed, with the same three failure forms in the two- and three-stroke fixtures. At 60 FPS, 105/105. Stroke count, hit count, canonical damage and per-hit responses all passed at both rates.
- A separate instrumentation copy reproduced the original results and measured adjacent samples two physics ticks apart at 30 FPS (one 33.33 ms process step), versus one physics tick at 60 FPS (one 16.67 ms process step). Example peaks, 30 vs 60: sword wind-up tip 0.73044 vs 0.37928 m; axe recovery-to-wind-up base 0.09329 vs 0.05485 m; axe wind-up base 0.29411 vs 0.14811 m. The unchanged metre limits are compared over different elapsed intervals; this identifies a sampling difference, not the cause of every pose delta or proof of visible smoothness. The 30 FPS close-up visual gate remains open. No animation, mechanics, test threshold, or asset changes.
- Evidence manifest SHA-256: `4d11eb3d6380d207742c835ef0ef6ace3fd11e4ffa8cc74b73d5dae3dadcb292`.

### Ridge relay checks grounding on the current physics tick
- With both actual M6 waves cleared, jumping on the last relay tick previously committed `ridge_defended` and opened the north-exit route even though the player was already airborne inside the ring. Sample relay grounding after player movement, using Ridge’s existing post-movement callback. An airborne tick resets relay time without recording the objective or recreating cleared enemies; landing must earn the full 18 seconds again. Wave rules, extraction, controls and interface styling are unchanged.
- From an isolated profile with five input-earned prerequisite clears, Godot 4.6.3 Linux headless `tests/test_ridge_relay_ground.gd -- --mode=boundary` reproduces one failure at `3a03243` (17.98333→18 s and prematurely stored objective); fixed 44/44. Real menu, game routes, weapon hits/game targets and Space are driven by synthetic inputs, with the existing aiming seam. Same-profile fresh process `--mode=read` 3/3, no primary or backup writes; five original receipts unchanged, one M6 payout, byte-identical final primary to normal straight-through M6 (43/43). Nearby pause/leave/redeploy 26/26; optional Ridge Signal scanner/settlement 70/70. No rendered, native input, or package claims.
- Evidence manifest SHA-256: cc476256339d37e2dfafaf412a73e3eca8fac973d95c9f6dfffd5e4cd8a092b5.

### Ridge Signal checks scanner grounding after current movement
- After the actual jammer is disabled, pressing Space on the last scanner hold tick used to write `ridge_signal_sampled` and consume the scanner while the player was airborne but still in reach. Scanner-only accrual and commit now validate the current floor, nearest reachable target and ownership after movement. Holding E through landing cannot resume: release and begin another 1.7-second hold. Existing pickup timing, prompts, objective rules and extraction are unchanged.
- From the isolated profile with six input-earned main clears, official Godot 4.6.3 Linux headless `tests/test_ridge_scanner_ground.gd -- --mode=side` reproduced the old failure at `9fa421e`; fixed 75/75 including prior out-of-reach and repress cases. The blocked jump leaves the exact profile and scanner intact. Fresh hold then normal extraction pays one archive, preserves all six receipts and gives the same final primary bytes as ordinary optional 56/56. Fresh read 3/3 without primary/backup writes; actual main Ridge 44/44. Synthetic input and existing camera seam only; no visual, native-device or package acceptance.
- Evidence manifest SHA-256: 8e069b72aa7fa9790a3e76069dc3d7ff67f0ae1787268542f7d54836ec824eb8.

### Depot checks grounded hold on the current tick
- From a normal M4 deployment after three input-earned clears, the original power and dispatch controls each consumed their target and recorded the objective when Space began on the last grounded E tick. Both jumps were inside actual control reach. Only the two controls now accrue and commit after movement; their current floor, reach and availability must still qualify. Landing while holding E does not resume, and a new one-second hold works. Pickup timing, gate lift, exit and UI are unchanged.
- Official Godot 4.6.3 Linux headless normal routes with synthetic input: old power and dispatch each reproduced one failure at `92553f4`; fixed boundary fixture 67/67, including both prior out-of-range/fresh-press checks, unchanged primary and backup during both interruptions, and real grounded exit. Standard M4 35/35, pause redeploy 20/20; fresh read 3/3 and no primary/backup rewrite. Both successful routes produce identical primary bytes with the same prior three receipts and one new manifest. No native-device, visual or package claim.
- Evidence manifest SHA-256: 4ff6c9e9d65cdb2c9a1c57564b7fd9494a6407a25f8a6b6f88b9ae0daffaabf4.

### Controller menu navigation through optional Ridge settlement
- New test-only acceptance uses a prior input-earned six-clear profile, without forcing widget focus. At 1280×720, normal D-pad focus reaches the campaign and Next, A selects each actual unlocked entry once, and the optional selection survives directional navigation back to Start. Menu browsing does not write the save. Focused A enters the real optional Ridge mission. After the ordinary route settles, B cannot dismiss/resume the paid sortie; A on the automatically focused Return goes back to the normal Start focus without modifying the save.
- Godot 4.6.3 Linux headless `tests/test_controller_campaign_finish.gd -- --mode=side` 45/45, fresh `--mode=read` 3/3 with stable primary/backup. Previous six receipts are exact, one archive is paid, and final primary matches the pointer-driven equivalent. Controller button events are synthetic; the field route uses synthetic keyboard/mouse and the existing aim seam. Not an all-controller run, visual/layout review, physical device test, or packaged-platform acceptance. No game code or UI change.
- Evidence manifest SHA-256: ba34ea2985deff226e81cae16d5e9b6908f852ae8e6a627ecca38ce9808a3472.

### Field guide identifies the correct stow input
- The keyboard H and controller Up captions called the guide toggle “stow”. The equipped rifle stays active and does not begin stowing on either toggle. The captions now say guide; retain keyboard F and identify controller-mode backpack equip/stow. LT, reload, bindings, animation, positions and style unchanged.
- Actual normal M6 deployment, physical-in-level pickup and synthetic 5/H/D-pad Up/F/Tab/click input in official Godot 4.6.3 Linux headless. The visible backpack Stow action and F both remove the rifle from the hand while retaining ownership. Old two text assertions fail; fixed 27/27, identical profile bytes. Custom-draw captions checked as source literals, not rendered or physical-controller evidence.
- Evidence manifest SHA-256: 5527befab2ab989f79fbeccaa33d337969e79507a1545b0322466ff16996e00a.

### Existing backpack Stow works with controller events
- Actual M6 deployment and rifle pickup/equip use synthetic mouse/keyboard from an input-earned five-clear profile. From the equipped field state onward only synthetic controller events are used: View opens the backpack and seeds its own focus, D-pad reaches main hand, A exposes the existing Stow button, and D-pad/A reaches and activates it without assigning focus directly. Stow occurs before B closes the backpack; ownership, 24/96 ammo and the same active sortie are retained. Primary and backup bytes do not change.
- Official Godot 4.6.3 Linux headless, 1280×720, `tests/test_pad_backpack_stow.gd -- --mode=stow`: 25/25. The existing default path from selected main hand to Stow took ten directional inputs at this size. No UI, bindings or animation change; no physical-device, rendered, all-controller sortie or package claim.
- Evidence manifest SHA-256: 72e9b4c7b558ce7104451f1749d8f2f31d72c653d4b0fc62c32b52e50d6237cc.

### Forest camera follows the crouch height spring in open air
- Normal blank-profile M1 at the open spawn, after the actual CameraRig process update: keyboard C caused a 0.780 m downward frame (16.67 ms), while the unchanged height spring called for 0.066 m. Player and interpolated positions, yaw/pitch, FOV and boom were stable, and no overhead or boom obstruction was observed. The old low-stance safety cap applied even in open air.
- When the nominal pivot is above the old cap, use the same camera sphere to verify its safe start is not already overlapping and its upward path is clear (including positive boom rise). Unclear or blocked keeps the old cap. The open-spawn first step is now 0.066 m, matching the existing spring; no framing, inputs, gains, world, UI or movement change. A pivot-only candidate that produced three lens overlaps in the tunnel was rejected.
- Official Godot 4.6.3 Linux headless synthetic input: original open-spawn fixture 10/11, fixed 11/11, same profile bytes; 81 scheduled transform samples each, no look injection. Authored roof test 4/4, 46 crouch and 96 slide/recovery samples without sphere overlap, including 38 samples in actual slide; old cap retained on blocked sweeps and a forced query-only initial overlap rejects upward travel. Existing camera 2/2 (600 point samples) and tunnel 3/3. No pixels, GPU frame cost, native device, complete sequence or first-person shake claim.
- Evidence manifest SHA-256: c5218b273615978ce3de51baa849a6c0eda1dbc4760f802ea34fce170ecf2ca2.

### Moving shoulder swap and existing view limits in normal Forest
- Exact current source exposes the shoulder camera, not a playable first-person mode. Normal M1 starts on the right shoulder. Synthetic right-stick reaches the authored −75° and +55° pitch limits without assigning camera angles. At the lower limit, held R3 while moving switches once to the left; 54 post-camera samples follow the existing exponential shoulder blend without obstruction (43 grounded; raw camera transforms and interpolated player reference retained). At the upper limit the boom reports actual obstruction; scroll-in reaches the positive 1.8 m zoom target on the same camera, not a first-person switch.
- Cloud Godot 4.6.3 Linux headless `tests/test_forest_controller_camera_limits.gd -- --mode=stick`: 15/15, normal menu mouse input and synthetic controller movement/look plus wheel input. Primary and backup bytes unchanged; test only. Not a visual, physical device, native, feet/frustum or packaged acceptance.
- Evidence manifest SHA-256: 6af662d0becc9ec67233cbbdd24e5c971b8ba7873441eec479eb1f58817f1229.

### Optional Pulse pickup refuses stale or already-airborne input
- Input-earned six-clear profile and ordinary optional deployment. Holding E from beyond Pulse reach into range does not acquire it. A genuine jump followed by a new E while already airborne and within reach leaves the target visible, collidable and unowned. Holding E across landing also does not pick it up. Release and fresh grounded E acquire it once; repeated E does not duplicate loot or write either save file. The regular jammer/sample/grounded-exit route grants one Pulse and archive only at settlement, without changing earlier receipts.
- Official Godot 4.6.3 Linux headless synthetic input, `tests/test_pulse_pickup_boundary.gd -- --mode=recover` 56/56; ordinary stock pickup/extraction 48/48 yields byte-identical primary. Same-profile fresh `--mode=pickup-read` 3/3 without primary/backup writes. Test only: no defect reproduced, no production or instant simultaneous-press order change, and no inventory-overflow, visual, native or package claim.
- Evidence manifest SHA-256: e9e82390c3ffde9ba7153ee6e30f296a469d78eb07323d8930b179f3565636c0.

### Mechanical character through a normal redeployment and first clear
- With a blank profile, the actual menu starts on human. Clicking the mechanical option persists the choice, and normal M1 deploy instantiates the original mechanical shell (50 parts, 65-bone skeleton, active animation tree). After a real supply pickup, the visible pause Redeploy abandons the first sortie unpaid and opens a fresh grounded, mechanical sortie without carrying prior field loot. Normal movement, both supplies, battery, console and exit complete the second sortie, pay exactly one recovery token and unlock the next operation; real Return keeps the mechanical selection.
- Official Godot 4.6.3 Linux headless `tests/test_robot_campaign_loop.gd -- --mode=robot` 39/39 with synthetic keyboard/mouse, no save seeding or teleport. Same-profile fresh `--mode=read` 4/4 with no primary/backup rewrite. Only the regression is added; no production, UI, visual, native-device or package claim.
- Evidence manifest SHA-256: d7af8e1657eb8147f494b12049fe17efd583b72d08da4edc969cae0b50aeaa85.

### Controller guide distinguishes LT block from aim
- In normal M6, the existing synthetic LT axis focuses with empty hands, actually blocks with the normally acquired sword, and aims rather than blocks after normal rifle pickup/equip. The old guide incorrectly described every held weapon as blocking. One existing caption now says melee block / firearm aim; all bindings, rows, coordinates, style, input and behavior are unchanged.
- Official Godot 4.6.3 Linux headless `tests/test_field_guide_lt.gd -- --mode=lt` 26/26, original fails only the caption check. Both save files are byte-identical. Existing guide/stow fixture 27/27. Keyboard/mouse for deployment and world pickup, synthetic LT for measured use. No rendered text, physical controller, platform or package claim.
- Evidence manifest SHA-256: 2d2e931f48d5f3d1a42cb3824054d12ce03989b58b63d17237d7a815ad1d323b.

### Backpack reflects live placement and rejects drops during a pending stow
- Normal M6, real View/B navigation and synthetic pointer drag of the equipped rifle. Old: the first drag queued (4,0), but a second drag to (7,0) while paused reported success although authority retained (4,0). On reopening, a new stowed-item drag really moved to (7,0), yet the grid kept displaying (4,0) because map-state publication was paused.
- During the backpack pause, read live equipment into the inventory view so it agrees with authority; weapon-grid drops query the existing move lock and reject a second request during pending stow. First requested placement, close/reopen, and subsequent fresh drag work; no layout, artwork, bindings, animation, transfer-policy or save changes.
- Godot 4.6.3 Linux headless `tests/test_backpack_busy_drop.gd -- --mode=busy` original 24/26, fixed 26/26. Existing controller Stow 25/25 and drag-close ownership 10/10. Primary and backup bytes match. No rendered pixels, physical devices or package claim.
- Evidence manifest SHA-256: 783d23e3761ed8abe60cdaa1d600d40bf76709c007e1e077f86bf24b14484cf6.

### Pine Survey: redeploy after the exit opens
- From an isolated profile with two ordinary earned clears (`tests/test_pine_first_two.gd -- --mode=first-two`), the actual M3 menu and field record both optical stations. At 17.9% of the real exit dwell, Pause → Redeploy closes the previous sortie as unpaid and opens a clean M3. Returning to the same exit and waiting does not settle; the new sortie must record both stations again. Recording them in reverse order and completing the normal exit pays one survey report and unlocks Depot, with both previous paid receipts unchanged.
- Run `tests/test_pine_survey_redeploy.gd -- --mode=redeploy` and then `--mode=read` in a fresh process on the same isolated game profile. Godot 4.6.3 Linux headless, synthetic keyboard/mouse and the existing relative camera look seam: 47/47 + 3/3. Actual debrief Return preserves the profile; idle restart preserves the primary and backup bytes. No production or package changes, no pixel, physical-control or native acceptance. Local evidence manifest SHA-256 `e1703992b5f2e35dd29c5ff4a2827a52cafb6a9eaf040f5ed67666396722e0cb`.

### Ridge backpack: armor selection no longer rolls back while paused
- With chest armor equipped by an ordinary E pickup, clicking the empty helmet slot left the armor authority on Helmet but reverted the backpack to Chest on the next frame. This exposed an enabled Drop Chest action after selecting an unrelated empty slot. The paused backpack now reads live armor state alongside live weapon state, without touching fall-only armor protection, pickup input, inventory rendering or layout.
- Real M6 menu, movement, single E pickup, Tab and button clicks in Godot 4.6.3 Linux headless (synthetic inputs): old 21/22, fixed 22/22. Empty Helmet remains selected with Drop disabled; explicit Chest removal and re-pickup still restore the original durability, with the primary and backup unchanged. Previous busy drag 26/26 and controller stow 25/25 remained green. No actual combat protection change, pixels, native device or package acceptance.
- Local evidence manifest SHA-256: b2bd73cb3f59a1f60fa04adbbe5e0ed3d5390c47eac96ef49fe728715392bca2.

### Ridge Signal Pulse pickup with a fragmented backpack
- On the ordinary optional route unlocked by six earned clears, acquire the authored axe, rifle and Prism, stow the axe with F, then use real backpack drags to place three blockers across the grid. Empty cells remain but none forms a contiguous 2×3 slot. E leaves the physical Pulse visible and collidable, with no inventory or active save changes. Moving only the axe frees usable space; a fresh E acquires one Pulse, repeat E cannot duplicate it, and possession alone does not pay a reward.
- The same sortie disables the jammer, records the sample and extracts normally. One Pulse and one archive are paid; a fresh menu reads the receipt with byte-identical primary and backup. From a normally earned six-clear isolated profile, run `tests/test_pulse_fragmented_bag.gd -- --mode=recover` then `tests/test_pulse_pickup_boundary.gd -- --mode=pickup-read` on the resulting profile in a fresh process. Godot 4.6.3 Linux headless, synthetic field and inventory inputs and the existing camera-look seam: 77/77 + 3/3. No injected equipment or direct mission commits, no production changes, and no rendered/native acceptance.
- Local evidence manifest SHA-256: 218b7e3e5e32733e6aac67810b6d9a0eb6213d6483e96e4175afbee3b3a1e9a2.

### Ridge rifle: interrupted reload and one replacement transfer
- From an isolated profile with five ordinarily earned campaign clears, actual M6 menu, WASD, E and 5 take the authored rifle; one accepted LMB shot moves 24/96 to 23/96. At 24.5% reload, either Escape → visible Resume or a normal Space jump interrupts the action without changing ammo. Holding the same R through resumption or landing does not restart it. After release, one new R completes one transfer to 24/95; firearm state and the live HUD values agree.
- Run `tests/test_ridge_reload_input.gd` with `--mode=reload-pause` or `--mode=reload-jump`, each on its own copy of that earned profile. Godot 4.6.3 Linux headless with synthetic inputs: 25/25 each. Main and backup bytes remain unchanged. No equipment/ammo/movement injection, production or sound changes, and no rendered animation, audible playback, device or package acceptance in these tests.
- Local evidence manifest SHA-256: 7ddb0526fa4624aac0d7b408e694d447f660a5f86ce54d7554285d9cfaa368f6.

### Ridge dry rifle: controller-only reload remains open
- Normal M6 entry/pickup/equip uses synthetic keyboard/mouse; from the first shot, synthetic controller RT fires all 24 rounds, leaving 0/96. Another press and 220 ticks of held RT neither fire nor auto-reload. View → D-pad → A at occupied main hand exposes the normal Stow action, not a visible reload button; B restores control at 0/96. Loaded InputMap contains keyboard R and no controller binding. Source HUD text at zero with spare ammunition is still “R 换弹”, not a verified rendered prompt.
- Keyboard R is a positive control, moving 0/96 to 24/72 with no extra shot and no campaign file mutation. On an isolated profile with five ordinary earned clears, run `tests/test_ridge_pad_dry_rifle.gd -- --mode=dry-controller`: 26/26 on Godot 4.6.3 Linux headless. This verifies existing behavior, not a new reload control or physical controller support. A future approved input choice should target the same reload action, verify no conflict with field and paused menu controls, and retain explicit, case-correct HUD copy and interruption behavior. No production, sound, native or package changes.
- Local evidence manifest SHA-256: 1fc7773b2cabc7b13c297fe22be4a2c4e1da6a938fe497e2630028faa2e79f25.

### Ridge controller reload: isolated RB preflight
- Test-only; no binding is shipped. From the ordinary M6 menu and existing earned profile, synthetic normal pickup/equip and RT leave 23/96. A temporary right-shoulder binding exists only inside `tests/qa_rb_reload_candidate.gd`. RB in open backpack and pause does not move focus, close the menu or refill; holding it through B and resuming does not start a reload. A fresh field RB with the trial binding transfers 24/95 once and agrees with the HUD. The unchanged baseline accepts R, not RB. Active sortie and primary/backup saves stay byte-identical after deployment.
- Pass modes `--mode=baseline` and `--mode=candidate` to the test in separate copies of an earned five-clear profile. Official Godot 4.6.3 Linux headless, synthetic input: 26/26 baseline, 25/25 candidate. No settlement, physical controller, rendered prompt, native package or production input acceptance. Report SHA-256: 0978b8cf733f793cf054017d3647a23333719914e13f34a4b8694f260db7ee2b.

### Ridge controller reload: terminal settlement preflight
- `tests/qa_rb_reload_settlement.gd -- --mode=dwell` uses its own copy of the five-clear earned profile. The temporary RB mapping exists only inside the test. Normal M6 pickup, two waves and 10 accepted rifle hits complete defense; leaving the north exit at 36.1% resets the countdown, and a fresh 181 qualifying ticks produce one earned settlement.
- On the actual settlement screen with a rifle at 14/96 and focus on Return, two RB presses held for 110 ticks each leave ammo, focus, screen, mission outcome and primary/backup bytes unchanged. The visible Return still opens the main menu. Official Godot 4.6.3 Linux headless with synthetic inputs: 50/50. First diagnostic invocation using a different route sampled too late to measure initial dwell (35 checks, 1 failure; no RB conclusion from it). No production binding, native pixels, physical controller, package or release. Manifest SHA-256: fb439fb469c5f56be09e2dd699769e6de31ad13e313291b5dc1f2041484c3556.

### Mechanical M1 continuous capture route: runtime rehearsal only
- New companion `tools/campaign/capture_m1_mechanical_route.gd` follows the normal menu and real synthetic input: select the mechanical shell, deploy M1, stand, use E and 5 for the authored rifle, aim with RMB, crouch and move under the ordinary open-ground camera, tap E for supply, open the real backpack, select the actual cargo cell and close back to the same live camera. The default capture runner is unchanged. This route does not go under a roof; roof coverage is still separate.
- Official Godot 4.6.3 Linux `--headless --fixed-fps 30`, empty isolated profile, companion arguments `--headless-check --evidence=ABSOLUTE_PATH`: 26/26, 10 marks, 941 process frames; no rendered image or media. First harness run incorrectly counted equipped rifle as a field cargo row; replay checks the real weapon and supply separately. Evidence manifest SHA-256: 6887c2d427e17eb013f516ab8d959094a3276389cc9a437caad78f1f0f7aed14.
- Before recording, explicitly verify a hardware-backed adapter with OpenGL Compatibility, and benchmark a short forest sample for wall time and actual output size. Old software Xvfb/menu-only probe is not qualification. Preserve 720p/30 and silent review output, using normal game scenes; review decoded shoulder framing and motion after recording. No production input/UI, media or release change.

### 机械骨骼 M1：真正进入森林的录制预检（2026-11-25）
- 基于 `936f504a53f3a75cfa93603978868f2418ee1914`，独立 Linux/X11 硬件录制入口，不动旧软件录制路径或生产场景。仅录制脚本与本记录变化。
- 在有权限的硬件 X11 会话和干净的精确源码 checkout 上，用 `ARC_MOVIE_SHA=<40位提交> ARC_MOVIE_GPU_REGEX='<实际GPU名称>' GODOT_BIN=<4.6.3官方二进制> bash tools/campaign/run-m1-mechanical-movie.sh <checkout> <新输出目录>`。使用隔离配置和新档，拒绝无 DISPLAY、主动强制软件以及 Godot 报告的已知软件或错误适配器。先实际选角色、进入森林、站立与瞄准并限时解码，再决定是否跑完整菜单—背包路线。完整档验证720p/30、事件、音轨缺席和完整解码后才输出 MP4；画面仍需人工逐段看。
- 精确比对261项生产输入，Godot 4.6.3 Linux 无窗口合成输入：预检416帧/5标记/14项、完整796帧/10标记/26项均通过；Bash语法与两种拒绝条件实测。记录清单SHA-256 `019bdc56c8b6fd62660065eb2342e0ecdaadc00beac56c2bd16f65430a8587b4`。当前云环境无 DISPLAY、无可见硬件设备；**没有新视频，也未验证硬件渲染或逐帧人物、无脚、低顶画面**。未触及用户电脑、发布包或 CI。

### 机械骨骼：低顶通道单独诊断（2026-11-25）
- 在正常主菜单实际选择机械骨骼，再由诊断脚本切换到含 1.35 m 低顶的原有 QA 场景 `scenes/main.tscn`。该场景不是 M1 森林，也不是菜单可选的训练场 `scenes/field_run.tscn`。从原出生点用 WASD 走到通道，不设坐标或修改摄像机；C 蹲下进入，再按 C 确认顶下无法起身，越过出口后用同一活动镜头自然站直。
- 在独立空档、官方 Godot 4.6.3 Linux、`--headless --fixed-fps 30 --script res://tools/campaign/capture_mechanical_qa_tunnel.gd -- --headless-check --evidence=ABSOLUTE_PATH` 合成键鼠复验：261 个引用文件身份一致，15/15 检查、6 个时间标记、100 个低顶内采样没有镜头碰撞球重叠。证据清单 SHA-256 `24268b0c3b4d90787dfb8909a3716e6adef011ad8913ab2232a1cbbff90dc75d`。
- 这里只新增诊断脚本和记录；M1 录制路线与生产相机未改。没有视频，未验证画面中身体/脚、过渡观感、真实设备或安装包。低顶镜头应作为单独的 QA 视频段标注，不能剪成 M1 内的事件。

### Ridge M6：收枪中断换弹并保留原弹数（2026-11-26）
- 在五项正常通关的隔离副本上，经实际菜单、WASD、E、5 获得步枪；普通 LMB 从 24/96 到 23/96，长按 R 至 24.5% 时正常 F 收枪。收枪取消尚未生效的换弹，收完保留枪及 23/96。
- 收起和用 5 重新取出期间一直按住 R，不触发旧重置快捷键，也不会续换弹。松开后新按一次 R，弹数一次变化到 24/95，HUD 与枪状态一致，主档备份字节未变。官方 Godot 4.6.3 Linux `--headless --fixed-fps 60`，合成键鼠，`tests/test_ridge_reload_input.gd -- --mode=reload-stow` 27/27。只加测试，不代表收枪姿势、音频、真实设备或安装包通过。
- 同轮另试低顶段云机软件录制，隔离 Xorg 未建立本地显示套接字，Godot 渲染未启动，没有生成视频；仍等可用的图形会话，未调用用户电脑。证据清单 SHA-256 `a7f0e8ba4a7155d7ac9dafb7a0dfd11c65edddab7100330210213933e077b0a4`。

### 机械骨骼 M1：站立和瞄准脚部构图诊断（2026-11-26）
- 精确核对基线 `a284faba639aa0fcd8e2430c28192078e9da80fc` 上 262 个原运行与录制输入，沿实际主菜单选角色、M1 入场、E/5 取枪、RMB 及背包原路线。工具在相机更新后只读取现有机械壳脚部两个网格的包围盒角点，没有改相机、姿态、资源或输入。
- 1280×720、Godot 4.6.3 Linux `--headless --fixed-fps 30 --script res://tools/campaign/probe_m1_mechanical_framing.gd -- --headless-check --evidence=ABSOLUTE_PATH`：原路线与取样共 30 项通过。开阔地站立 12 帧中，两脚包围盒完全低于画面下边缘的帧数为 **0/12**，最高角点最靠画内约 49.5 px。步枪瞄准 **12/12** 完全低于下沿，最小余量约 280.5 px。
- 包围盒有角进入画面范围不证明实际鞋面可见；没有渲染、遮挡、人体或用户视角验收。下一次同构图实录先查站立，不用瞄准帧替代，也不据包围盒擅自抬镜头。证据清单 SHA-256 `3b646d5855b17eb12e9e96eb5e8c9844fef5af85184b44936559e2a67dd4ec4a`。只加诊断工具和记录，正式相机、输入、主分支和发布均不改。

### M5 泄洪渠：东桥过流后不重开的同局恢复（2026-11-26）
- 用四次正常已结算的隔离档进入 M5。东桥行至中段触发自然涨水及过流，北门拒绝停留结算。反向从西桥折返南岸，不记录成功或付款，也未更改原出击、主档和备份。
- 同一角色和出击从南岸正向过西桥，通过北门真实停留结算，一份报告只付一次且回执使用原出击 ID。可见 Return 回主菜单及新进程回读均不改已结算双档。复用普通键鼠流程，未改任务或玩家逻辑。
- 基线 `5c5f5558939cb581eb593732383ad8044b656562` 核对264个输入，官方 Godot 4.6.3 Linux/headless 固定60，以合成输入跑 `tests/test_floodway_input.gd -- --mode=wet-same-sortie` 75/75，新进程 `read` 3/3，旧 `wet` 重新部署分支 38/38。清单 SHA-256 `87f92e511efa7e29e288a0aa9d09c3587227614466429d7ebfe58280c0fb3eb4`。仅回归，无实录、实体键鼠或发布验收。

### 机械骨骼 M1：正式录制从干净菜单开始（2026-11-26）
- 森林预检退出时会留下机械骨骼选择和活动出击。若正式录制复用其存档，菜单会收尾为一次弃局；仅判断无活动出击会误放行。录制器复用同一导入工程，但导入、预检、正式录制各用独立数据目录；每次录制启动前要求空目录，路线还要求默认人类、无回执/活动出击，且真实菜单没有恢复提示。
- 固定 Godot 4.6.3 Linux 无窗口合成输入：独立预检 15/15、完整路线加构图检查 31/31。故意重用预检档时实测菜单为机械骨骼且已有一条弃局回执，明确显示未完成行动已收尾；新检查在第一个录制标记前拒绝。站立标记后预留18帧不输入，独立12帧站立结果仍有脚部包围盒入画风险，12帧瞄准皆在画面下边缘之外；没有实际像素验收。只改录制工具和记录，无用户设备、发行或生产改动。证据清单 SHA-256 `3b9aea31839d54417452a353cd3c9aa6ebe50682dfea3481a46ba2c0fa87f410`。

### 机械骨骼 M1：脚部风险并非只有包围盒（2026-11-26）
- 以 `2f81b8b4c7d88b73d26e9dd73ffcc2d73abaa095` 实际菜单、M1 与原相机，保留无输入站立窗及正常瞄准，按现用骨骼姿态投影两只脚网格各 630 个实际三角形顶点，而非只看包围盒。1280×720 无渲染投影：站立 12/12 帧至少有一顶点进入视口，最靠画内约 34.3 px；瞄准 12/12 帧全部顶点低于下沿，最近约 312.6 px。
- 核对 263 项运行输入，Godot 4.6.3 Linux 无窗口合成键鼠整条路线及构图测量 31/31。未判遮挡、材质、LOD 或实际像素；不据此宣称肉眼看到脚，也不改生产镜头。只升级同一诊断工具，下轮用真实站立画面确认，不重复细化投影。证据清单 SHA-256 `5ac792b8a8796d44466543088b37146ca028aba3c792182d0b586bd792c46c52`。

### 松林默认站立构图：实图复现并修正露脚（2026-11-26）
- 基于 `69326637aaab66ea5ec96fc0aac69dec99152ad2`，校验 260 个生产运行文件，在云端桌面的 Godot 4.6.3 官方 X11/OpenGL Compatibility（llvmpipe 软件渲染）通过原菜单正常进入机械骨骼 M1。1280×720 稳定站立原图确实露左脚。仅在松林场景将站立相机枢轴 1.68→1.80 m、初始俯仰 1.5→4.5°；不改玩家/相机代码、鼠标/手柄俯仰限位、蹲伏高度、其他地图、碰撞规则、UI 或资源。共享松林场景的其他任务会继承默认构图，不能说它们已验。
- 对照使用同一采集入口和出生点，独立新档、合成键鼠；站立、常规拾取及瞄准前后各 5 个事件全部完成。逐张看四张真实场景 PNG：新站立与瞄准都未见脚，瞄准画面仍显示枪、准星和弹量，FOV 同为 53.94°；新值的独立无窗口整条菜单/动作/背包路线 31/31。实际采样站立的脚部网格离下沿最近约 4.4px，不能外推所有宽高比。没有连续动态、低顶、物理设备或正式安装包验收；手动低头的代码没改，不把它当本轮实操通过。
- 站立原图 SHA-256（前）`013cb714630f297a05110d65ef9be50c6351f807bd752d3985c9ccb7a0781506`、（后）`dd075fe9f4722d6394278ef6b4b47ac1f721382fadb0dff20d457a517c1fd665`；四帧与两轮证据清单 SHA-256 `9c5a4b22fa503e312c9422fd5470b5f69654d2753e0b090bf232d2a95e0f2056`。不动主分支或发行包。

### 松林机械骨骼：蹲起与背包返回的连续画面（2026-11-26）
- 运行基线 `26a0a100857b19e4e8866d2a790365b542b7fcda`，按 Git blob 复核 260 个生产输入；官方 Godot 4.6.3 Linux 云桌面 X11、OpenGL Compatibility / Mesa llvmpipe，隔离空档、正常菜单入场、合成键鼠。新增独立录制脚本不改生产场景/相机/背包。可在可用 X11 上以空 `XDG_DATA_HOME`、`--resolution 1280x720 --audio-driver Dummy --rendering-method gl_compatibility --fixed-fps 30 --script res://tools/campaign/capture_cloud_motion_segments.gd -- --evidence=绝对路径` 重放；仅连续采关键短段，不是全程录制或帧率指标。
- 实际解码并逐格检查：退瞄叠加按 C 下蹲 17 帧，横移可见，不能归因于蹲伏；箱边原地起身 19 帧，已见顺向抬升、相机横向两轴位置不变，未重现横摆；背包 35 帧，Tab 打开，合成鼠标选中刚捡的任务物资格，Tab 返回同一个视角，之后仍可移动。背包这段镜头位置不变。不外推其他构图、真实设备或 Windows/macOS 安装包通过。
- 三段均 1280×720、30 帧/秒的回放时间、全解码通过；源运行动线 10 标记/无断言失败。动线 JSON SHA-256 `ceaabf5d38a24ac6ee31ab200f199954e4461b4729de9de4f717f382af3728df`。MP4 摘要（下蹲／起身／背包）：`40c01620ffbabcc19ec29f9aeba2b8ee99bfb0af752cff760386b83fc76c74d3`、`11269d3b382862d4792d80baf4cbec27f57f82cac77fb4d425245c8aebc56275`、`8f35111d2bb8e36057de83253cada7170a5513ac5d1a064610b0f1e659f59b33`。独立 QA 低顶与不含退瞄的站→蹲仍需单独核实，不动主分支和旧发行。

### 独立 QA 低顶：实画复现出洞丢失角色（2026-11-26）
- 运行基线 `26a0a100857b19e4e8866d2a790365b542b7fcda`，同 260 个游戏输入、独立空档、真实 Godot 4.6.3 云桌面 X11 / llvmpipe、合成键鼠。使用同上启动参数，脚本改为 `capture_cloud_lowroof.gd`；正式菜单选机械骨骼后进入独立 `scenes/main.tscn`，不是松林任务或可选训练场。
- 16 帧低顶内按 C 仍蹲，镜头位置不变；出口 30 连续帧逐格看见第 16–23 帧角色不可见，第 24 帧重新出现（0 起算）。第 15→16 帧，角色前进约 6.7 cm，镜头却沿通道突进约 1.00 m，且当时程序仍报告蹲伏。后续同镜头正常站直；97 个顶下相机球样本无重叠，不能覆盖出洞构图失败。低顶整体未通过；下一步只修这个最小复现，先验证几何安全再看同机位前后连续帧。不能强显角色、透墙或禁用碰撞来假修。
- 1280×720/30 回放，两段全部解码。退出段 MP4 SHA-256 `25d02766a393447cd8379a880e674af0b50067dfe640515201592c225d4eaff5`，顶下按键段 `25ad4b73160286397662cc9902db5788ae2d899992b786dcd8cafea99b26ef3f`，路线 `d9e096b099f7092982a7be2ba3e38d93f7faad3790544052ba1938b3c97722f2`。只添证据工具/记录，未改镜头或发行包。

### 低顶出洞镜头修正与松林分离输入（2026-11-26）
- 原通道第 15→16 帧角色仍蹲，枢轴 0.901→1.151 m、可用镜臂 1.053→0.096 m，引发既有近距遮角色。修复只在低顶限高确实生效后的恢复区间保住上一安全枢轴高度，再按原速率逐步抬升。重新扫掠肩部和镜臂，检查起点与实际镜球，真正受阻仍允许快速收镜及既有角色遮罩。没有改场景、碰撞层、人体、控制或 UI。
- 基线与候选同路线，准确 260 个运行文件中只替换 CameraRig，官方 Godot 4.6.3 Linux X11/OpenGL Compatibility／llvmpipe、隔离空档、合成键鼠，1280×720/30 独立 QA 通道，非松林。逐格 16 帧顶下按 C 保持低姿、30 帧出洞原 8 帧消失→0，最大相邻镜头位移 1.004→0.204 m；候选 46 个录制点镜球无重叠、97 顶下样本无重叠，最终正常站直。同画面对比 SHA-256 `0a4bbf9b3492ce4b70a2d4859ee63a3af4142f1c21540bc4b51016c802c9fa59`，候选路线 `9250aaa097744f5e42b41658b73aae67c5c76fd90c8a7f6cbe1036a492845684`。
- 新测试 `tests/test_camera_roof_exit_continuity.gd`，固定 30 帧合成输入、独立空档、传入 `--headless-check --evidence=绝对路径`。原动态障碍/场景/低顶滑铲/枪械 FOV/落地/松林蹲伏-俯仰手柄等 7 个无窗口脚本均退 0。只覆盖列明路径，不代表所有屋檐、真人操控或原生双平台打包验收。
- 松林在同站位分别只松右键、待中立稳定后只按 C（前一生产基线）。14+14 连续实画和相机更新后的数据：退瞄侧移 0.117 m、后退 0.626 m，FOV 52→63.77°（采样窗内），yaw 未变；单独蹲下水平位置与 yaw 均不变，下移约 0.615 m，近景枝叶仍会挡住角色。退瞄横移和枝叶遮挡不是本次低顶修复，不冒充通过。对比 SHA-256 `a8465d5ad9f7d37e77d074e881f5e10859eec9d53404630a1034528a98dc00cf`，路线 `8daa5afe3cbf7c8c9a905f09fd71ee3f94a0ef84be14dc0a8923327776db0e3c`。无正式包、实际目标设备及真实性能。

### 松林入口单株松苗遮挡（2026-11-26）
- 基线 `ee1546929aa24aa4788ecb96a9f4c180abff49a9`，云桌面官方 Godot 4.6.3/X11 OpenGL Compatibility / llvmpipe，隔离档、正常菜单选机械骨骼进入 M1、拾取步枪后分别退瞄与蹲伏。在完全相同的玩家坐标、相机坐标、FOV 70° 和蹲伏采样点做实际渲染。逐层隔离仅用于诊断，隐藏近景松树层时遮挡消失，单独隔离冷杉层或地被不消失。
- 生产改动仅本地图一株无碰撞松苗（源松树数组第 702 行，0 起）横移 1.13 m；保留源文件、株数、种类、大小、朝向、相对地面高度及 LOD。核对 260 个运行 blob，仅 `pine_forest_stage.gd` 不同。前后实际场景读取全部 1284 松树和 1923 冷杉矩阵，仅该株平移；1825 个静态碰撞节点指纹（含 1824 株树干碰撞及地形）、采样近远计数 64/736 一致。未加镜头遮盖、未删树、未改相机或物理。
- 1280×720 逐格查 9 个实际画面（帧 0、4–10、13；不是完整视频），原遮挡位置附近的角色上身可见。1280×800 同一入口的站立、举枪瞄准、原地蹲伏三个真实样本也已查，站立与瞄准样本未见脚、蹲姿仍可露脚；未覆盖其他地段、动态旋转、默认人类全程或全 UI 比例。二者均为云机源码软件渲染，不是物理设备或安装包验收。
- 720 前后同采样点原图 SHA-256 `6da5b1df8a094fffc83a2f6b6f78cc3647477f8edc45399f04d5351df9760bdb`、`f20703f7f9210a4c4f549a94b794746920c79a98a2488301819717baa20896c1`，800 路线 `5f348d681d6ade4f1350420f42e18f2aee297ed39e00f403c5552f0798ba2c35`；不改主分支、旧包和发行状态。

### 松林原收枪：实际越肩视角复核（2026-11-26）
- 基线 `cefdcc106159950b69cb37d58e7eaaea4b3bc8a3` 核对 261 个运行和基础输入文件。独立空档、官方 Godot 4.6.3 云机 X11 / OpenGL Compatibility / llvmpipe；正常菜单选机械骨骼进入 M1，用 E、5、F 按原逻辑拿取、装备、收枪。1080p/实体设备未测。1280×720、30 Hz 固定模拟每 2 帧读取一张原画面，15 fps 对应时间回放，未插帧；28 帧全解码、19 收枪中、6 稳定背挂，24/96 未变。
- 原越肩实画前段有非常明显的右侧外摆，随后抬起绕到背后，右手松开后枪仍留在背上。没有通过用户要求的短路径；背侧镜头不能确认两腕及过肩接触。下一轮先补同游戏同原动画的侧视近景，量数字只定位，不替代画面。未改原动作、玩法、镜头与发行。
- 新录制入口 `tools/campaign/capture_cloud_rifle_stow.gd`，以空 `XDG_DATA_HOME` 及 `--fixed-fps 30 --resolution 1280x720 --audio-driver Dummy --rendering-method gl_compatibility --script res://tools/campaign/capture_cloud_rifle_stow.gd -- --evidence=绝对路径`，实画与无窗口预检各独立档。MP4 SHA-256 `50665cbeac96e5728913a80cc76da47afa6f3ac9fdea3095df5681f25acd4272`，路线 `46fbf0dd2b20e02c5d5c1b5f423365d894c3ee4a1adca4957f8b4cac4cad9bd2`。

- 同一 M1/F 输入另采固定右后近景，原模型、动作、正式镜头未动，副相机只用于审查。28 张真实 1280×720 画面、15 fps 窗口完整解码；可见左手先松、右手抬枪过肩，枪靠到背挂处后才放下右手。头肩同侧投影有数帧重叠，不能据单角度判穿模、也不能证明指间全程贴合。稳定背挂和弹量不变不代表通过。侧视脚本 `tools/campaign/capture_cloud_rifle_stow_side.gd`；MP4 `4ef1e5c8d8f3a68aa13c7380ea417f0d6a196654afb8cc35e58305932b56dce7`，路线 `1c8f652ec5793824b1a1ecd927edc80558b061115d1e93ace9dc4151610415a4`。更窄路线仍在隔离副本，未纳入生产。

- 同固定侧后角度，原版与只收窄三个中间横向关键点的隔离候选各录 28 帧，完整解码。实测武器世界坐标的外摆峰值相对起手从 0.31812 降至 0.22671 m；时序、背挂及弹量不变。无窗口原收枪 18/18，背挂后拾取及相对附着回归通过（后者首次缺测试输出目录，建立隔离目录后重试）。逐帧对比可见候选过肩时更贴头肩，但单侧投影不足以判断穿模；更关键是仍先向右，没有实现用户要求的短向内/左路线。**候选未采纳，生产动画未改。** 不再无目的叠加右移微调；下一次用相对骨骼姿态或相反角度确认净空，再对准正确路径。对比视频 `7181b1d76251b7cfe74ed5747aef384dbff85302ff889a181143d76412e89e5c`，候选路线 `6405e811c239b1897c6784aa3a3a03577d7921d5d16d1f28e4b42d072f68c80c`。无发版。

### 松林机械骨骼收枪：原资产表面相交诊断（2026-11-26）
- 同正常 M1/F 合成键鼠路线、精确开发基线 `8b41d61ac0ade31d00e239391e932f33849de898`。Godot 4.6.3 Linux 无窗口，晚采样读取当前机械壳 9 个头颈/躯干/上臂网格与枪模型 89 个可见网格，只分析 0–0.94 秒背挂前。原网格三角面在实际姿态中，用边与相对三角面的严格面内非共面交叉测试，不以投影、骨骼锚误差或包围盒重合证穿模，也不覆盖完全包含、共面、采样间隙、人类模型或背挂之后。
- 原动作 30 Hz 密采在 0.33–0.67 秒有 5 个采样点，枪的网格与机械右上臂外壳相交；该组没检出头部相交。先前右侧收窄版在 15 Hz 同样有 3 点右臂相交，并非通过。隔离试 5 条更向内的备选，未采纳任何一条。D 在 15 Hz 未检出，但 30 Hz 发现约 0.633 秒枪与头网格相交，且仍有初段右移。仅缩短右外摆或稀疏采样通过不足以发布。
- 重放：空 `XDG_DATA_HOME`、Godot `--headless --fixed-fps 30 --script res://tools/campaign/probe_cloud_rifle_stow_geometry.gd -- --headless-check --dense --evidence=绝对输出路径`；使用同目录新生成的 `geometry.json` 调用 `python tools/campaign/check_stow_surface_crossings.py <geometry.json>`（NumPy）。脚本只输出诊断，不调整原生产或设验收通过。原及 D 的密采摘要 SHA-256 `737e0602ad527b246790e47e954ebbda52a371fdd8407d3099bd78ed4f06efc3`。未修改游戏动作或发行。

### 默认人类收枪：蒙皮原网格与同帧画面（2026-11-26）
- 同正常 M1 菜单默认人类，E/5/F，原生产动画和原资产；固定审查相机不进入生产。官方 Godot 4.6.3 Linux/X11 llvmpipe、1280×720、合成键鼠。实际拍取备枪、抬枪、已背挂三个姿势；蒙皮读取发生在对应强制画面更新之后，文件记录进程帧和物理帧。引擎接口只用于隔离诊断，参考 https://docs.godotengine.org/en/4.6/classes/class_meshinstance3d.html#class-meshinstance3d-method-bake-mesh-from-current-skeleton-pose 。四网格均有有效蒙皮绑定，无 blend shapes；主体 10606、裤子 2568 个三角面，三帧快照变形散列各异。无窗口该接口确实返回空几何，本验证没有把空数组当通过。
- 配对的实际蒙皮及原步枪网格，在选定抬枪帧 10（游戏记录计时约 0.533 秒）用相同非共面三角面检查，证实主体与枪托在右上臂区域相交；握把附近交点属另一组，不能用它们判定穿模。只采三个姿势、不覆盖完整动作、服装组合、目标平台或帧间接触；不声称穿头、修复、发行或正式验收。
- 同帧截图投影是诊断标记，不是改后的游戏图。路线 SHA-256 `f773900f9053901e707385588094f4f4b9383a9ed4cbc7060811e2b24ec72d62`，抬枪网格 `939648e755673fc7122b5857ab5902206f7688fb0610026a62bc3b45ade6fc5a`。源稿 `tools/campaign/probe_cloud_human_skin_surface.gd` 使用空 `XDG_DATA_HOME`、实际 X11、原 1280×720 固定 30 fps 启动及 `--evidence=绝对输出路径`，只输出诊断。可用上一节表面交叉脚本读取 `mesh-10.json`。收枪最终门槛须覆盖默认人类和机械壳，并核紧密采样/多视角。

## M1 走近停步拾取与贴树转身（2026-11-26）
- 以 `f1ce2d38c99bf796a7fcdc9b8b758dc2b6fa386f` 为开发基线，逐个核对 261 个运行时 Blob。官方 Godot 4.6.3、云端 Linux X11/Compatibility/Mesa llvmpipe，正常菜单进 M1，默认人类、独立空档、合成键鼠，不传送。720p 两段按 30 个连续进程采样/秒编码，不是设备输入或实测帧率。
- 第一段 25 帧，正常 WASD 接近后松键，单按 E 开箱、物资只加一次。最后 10 个相邻间隔内机位全程范围约 0.26 mm；这条路线没有复现停稳后持续振荡。头部、脚部、其他地段、设备和画质未综合验收。
- 第二段在真实松树中心约 1.32 m 处合成移动鼠标转约 121 度，32 帧逐张捕获。第 11、18 帧机位一步移动 0.90、0.81 m；镜臂同步骤缩 0.94、0.87 m 并触发遮挡，不在采样到树批次变化的帧。输入停止后最后 10 个间隔镜头稳定，未隐去角色；有枝叶短暂越过画面及近距急收，仍需改善，不能将所有林段抖动归因于树 LOD 或宣布通过。保留避撞安全，下一步先定位命中的具体碰撞体，实画对照更早、更平缓的收镜候选，不扩大树资产或游戏 UI 变更。
- 仅录制/记录，无生产运行、发布包或 CI 变更。其中 trace SHA-256 `6ef32bc7b21d4e0eda5a4962fe9ac42620c89fd0db56e97f34b569dceeb21ff5`，拾取 MP4 `821bad547cb1878847c8ae16207bf2498379c5ddc8196e8b9d244afe44842f28`，贴树 MP4 `8a97ea9afce0a27d23896e7aa212a7c6475a3007294c910f4e3dfd81f0a65e6e`。两段全解码。

## M1 贴树急收：窄范围预收修复（2026-11-26）
- 正常 M1、Godot 4.6.3 基线 `946cc7561a97472e49fff80bc625416b71b89ecb`。单独回放以同一球形、起点、肩/臂方向、遮罩与排除来区分两段扫掠；探测 unsafe 距离后的零速接触和起点重叠分别记录。与原实画角输入对齐的回放最大镜位差 0.0161 mm。首次碰的是冷杉 `SourceTrunkfir1861`（形状 1），第二次是松树 `SourceTrunkpine264`（形状 0），都在镜臂而非肩部。半速仍命中同样树干，不归因于 LOD。
- 只在已落地、未低顶、未瞄准且有明显转向的局内视角，朝当前转动方向做至多五组短角度前探，提前趋近安全距离。保留本帧原硬裁限、人物近距遮挡规则、低顶路径和操作。资产、UI、视角输入与 FOV 不变。活跃条件下新增最多 10 次形状扫掠，从未当作整局性能实测。
- 真实云机 X11 llvmpipe，正常 M1 默认人类，独立空档，同输入速度，各 32 连续帧 720p：画面与记录核对玩家位置、朝向、FOV、转角、物资和最终机位完全匹配。最大单帧位移 0.898→0.369 m；两次急收已摊开，32 个候选采样未查出镜头球穿碰撞或角色隐去，最近镜臂 0.612 m 不变。实际画面仍有短促枝叶挡视线，非本修复宣告消除。对照 MP4 32 帧全解码，SHA-256 `7452b149cec6537bbade38b256269134b0c1fdb7b91737660f811949c61f3ce4`；运行 trace SHA-256 `85941afb2996aa1d325ce720e373cba10e2c2ff0cc7e5a314b1b11ebd96ce695`。
- 隔离无窗口：半速峰值 1.150→0.227 m；原速立刻反转 .898→.369 m；各 48 点没有镜球重叠，不代实画。六个既有回归（clearance、field、rifle、low roof、motion、forest transition）通过；独立低顶回归用正确的 `--headless-check --evidence` 复验，97 个采样无穿顶，出洞峰值仍 0.204 m；第一次未给参数退出为调用缺项。只推开发分支，不是完整实拍、硬件/性能或发行包验收。

## M1 物资箱旁的冷杉低枝遮挡（2026-11-26）
- 基线 `be5b06bc328a81ac5f2dbbe71fa5c8c0c9d4f961` 的正常 M1 云机 X11/llvmpipe，回放同一转身，镜位和人物位置与上一轮逐点一致。14–16 帧同镜位抓图；第 15 帧分别隔离五个渲染层和 4.5 m 内八棵树的近景绘制。单独排除 `fir1861` 的近景绘制清除主要枝挡；排除其他七棵不是同样结果；随后还原，未影响碰撞。隔离 trace SHA-256 `6ba043c6ee7ac31d6cb6bd2908b585d04aae266f6d2a648a54e82e3da3db2156`。
- 只对该株匹配源种名/位置的冷杉生成近绘制变体，原位保留树，面向路线的少数低枝顶点渐变抬高，最大世界垂直约 0.37 m（1.35 × .2713），共享 GLB、其他树、主干/枯枝、原远景网格、原地形、碰撞、相机与 UI 都不变。靠近时以单独近景实例替换一个批中实例，不叠绘；离开按现有迟滞切换远树。未跑硬件性能。
- 集成候选正常入场、拾取、转身，共 57 个采样的角色位置、镜位、朝向、FOV、镜臂、碰撞标记、LOD 数值与输入逐点相同。实际云机 720p 软件渲染抓了 8 个关键帧，已核过近景原位不叠绘；14–16 同镜位图可见上身，原 15–16 帧前景枝叶不再挡住脸。不是完整动态、其他地段、其他任务或发行验收。集成 trace SHA-256 `eda4058d75c992fd4459d387540246b9a8020f425883fefdc417e50e0dac3227`，前后图 SHA-256 `1d4c6701933967a1a91c2ecf830a176b7284c41be4e10aa120137b21c0f52964`。
- 限定无窗口：1284 + 1923 植被变换、1825 个静态碰撞体（含 1824 树干）的形状点、矩阵和层复合 SHA-256 完全一致 `bd525ac4132b7596bcd3d46d9a86f14efb5760133bbd6dd9e8f012fbc5e8a88b`；六个距离探针的近远数量、迟滞状态一致，单株近实例按预期切换。Dummy 不支持读回 MultiMesh 变换，未把这部分当真实远端像素验证。

## 贴树转身预收的采样率一致性（2026-11-26）
- 帧增量阈值 0.012 rad 在 120 镜头步/秒使 45°/s 转身失去预收；修正为 0.36 rad/s 乘本步 dt，与已验 30 Hz 门限相同。硬避撞、树木、角色、输入、镜头状态均不改。
- 正常 M1 入场和拾取后，在同一实际地形与停靠姿势，用固定时间步调用真实镜头更新，等速 45°/s × 3 秒。无窗口 30、60 步/秒这条采样的原/新数值逐点相同；120 步/秒原无提前预收，峰值 1.3565→0.0493 m，各 360 个样本未测到镜球穿碰撞。固定 30 原验收按键路线依然是 0.369 m 峰值，七个镜头回归通过。
- 云机 X11 llvmpipe 暂停其它游戏更新，测试模式只交替阈值，对等角序列记录关键帧。第一批没有等待机位提交，图相同并作废；第二批每个关键帧等待机位提交后实渲，峰值 1.3542→0.0493 m，等角度 105.000→105.375° 的命中帧仍服从同一 1.018 m 硬裁限。不是云机或本机达到 120 FPS 的性能测试，不是动态完整游玩。有效 trace SHA-256 `4ec3078d86114ccc4800703fbc0004848c79c5ade853cc767e612e22ad09abf4`；同角度对照图 `d4c8ab400449b3ca4068859008f1cd0e527644452313d5f28fe6a59072c3d103`。

## M1 同架次接电取消、供电成功与撤离画面（2026-11-26）
- 云机恢复并逐个比对基线 `1ea9371bd29f69848e58d6ca54c2b47493519820` 的 259 个运行时文件及 1 个路由夹具。Godot 4.6.3 X11/Compatibility llvmpipe 720p；正常菜单、默认人类、空隔离档、合成键鼠，不传送、不写强制完成。先后取得两箱和电池，正常走到供电台；这不是 M2 北侧中继。
- 同一 `sortie-1`：按住 E 到所录峰值 58.7% 后松开，零进度且未供电，原控制台仍能操作，HUD 报取消；再次按住从约 5.3% 开始，目标变为前往撤离区、控制台亮灯，尚无结算。步行抵达并停留，所录尾段从约 90% 撤离到成功结算；正常按钮返回菜单。独立进程只读回该真实录制档，恰好一张 M1 成功回执和一件奖励，存档和备份的字节均不变。
- 采样帧：取消 10、供电 12、撤离/结算 16，30 Hz 进程每隔一帧采集，15 fps 编码，全解码 38 帧；三段剪接、有标题条、静音，不是完整实录、真实帧率/系统设备或正式包验收。不改玩法/UI/镜头。MP4 SHA-256 `aa0d01d4c97f87c403f0ef180c28dfc0f146c71493c424b5a9cea91b0da2f7da`；实画 trace `6711127d2afcb584605911aa5d7313a03ae92ece6c7d4b53230e53e95ff0bb07`；关键帧对照 `f03147068f4e19cec8d5692a951fe4fd5d53a652541c29c7627b4a551f492db1`。

## M2 北侧中继、取记录与返营画面（2026-11-26）
- 精确 `a953adf3621d47b6eee506eddf9614ed8673f2a0` 运行源码/资产和三项路由测试依赖逐个比对，共 262 项。使用上轮实际 M1 成功档的主备文件原字节副本，真实菜单正常开出独立 M2 `sortie-2`，不灌奖励、不传送。Godot 4.6.3 云 Linux X11/llvmpipe、720p，合成键鼠。
- 进入距离前按住 E，实画提示松开再按、零进度；释放后新按住才启动北侧中继并换目标。正常沿溪返回，单按 E 取记录；任务背包实际点中“中继记录”，非通用物资或电池，查看后回同局，未提前领取。南营停留正常结算，M1 原回执不变，M2 奖励一份、解锁但未完成 M3。重新开进程回读两张回执和各一份奖励，主备档均 SHA-256 不变。
- 三段动图原始 8+5+12 帧，固定 30 进程 Hz 每两步采样，15 fps 共 25 帧全解码；两张独立采样（松开提示、背包）进入六格关键帧图。是同一局的剪接短片，不是完整录像、设备 FPS 或发布包验收。视频 `3d73452754cc6ed61b49a6d7888cb1b304dbe78702928c0ee066c02153abe593`、截图 `5363f7070fde927394b1f4b1fe75ca9a42ea9c71f796ced2a3a47973baeeaaae`、运行 trace `c9570e6db57f02ba1bc9d9bfd6b1b6703cf585e1f931b05264f9bb42ccb3f6f1`。仅验证工具与文档，不改玩法、布局或发行包。

## M3 双点实勘、取消与目标切换的 1280×800 证据（2026-11-26）
- 基线 `0edf967d7b67e7e8837a2603964ce853002d9a7c`；源码、场景、素材及实际复用路由逐一证实 264 项。用真实 M2 结算档主备的副本，在普通菜单选第三关，`sortie-3`；默认人类，实际 WASD / 合成右键，摄像机引导仅用既有 look 测试接口，不直接触发任务或付款。第一版以固定等待误估 30 Hz 路由的部分进度，未产录制；换实际进度门槛后成功，行为没有改。
- 南点原图显示右键聚焦、松开提示取消、清零而不留进度。重新连续对准才提交，标记由南点转北点；第二次才亮北灯并把目标切到北撤离区。正常走到撤离停留，画面显示唯一观测报告；重开保留三个真实独立回执、三项奖励各一，解锁维修调度关，主备档未改。
- Godot 4.6.3 X11/llvmpipe，原图 1280×800。视频为同一局连续片段的剪接（8+11+11 帧、每两 process 步采样、15 fps 全解码）；另有一张结算原帧。查看原像素确认“保持对准”和填充条可辨，9 张填充采样对邻近地面的最小帧中位约 4.05:1，但亮纹理局部降到约 2:1，未填充轨道偏淡，南点低灌木仍遮少量人物侧身，未挡任务点及其提示。不泛化其它光线/缩放；没有重做 UI、树木或字体。
- MP4 SHA-256 `c0ad82e2d5bd421f5bc917e94eb4c83f79583760a098dbbbad24174d6ad67484`，截图 `19e69f71a2340363194f00c73b26d173fdcd5fc51f7f83c8e736e0ecdbcf057d`，trace `8d031c1045e168cd198cab8031257aeb71410a38c205d1ed04359db8dd99a9e3`，像素数据 `3d9f324f71866d68ea4556081e784698e1c32e816d8ad6a01ebbb4f379f17075`。仅源码验收证据、不算完整录像、实际设备性能或正式双平台包。

## M4 货运站供电、调度与同局撤离（2026-11-26）
- 基线 `73af1477ab03a0a4cad912d97c73f8d477f037dd`，与 GitHub 树逐字节核对 262 项实际加载源码、资源和复用测试。沿真正 M3 结算主备档副本，从主菜单到默认人类的 `sortie-4`，只用真实菜单控件及合成 WASD/E（没有传送、改任务标志或发奖）。
- W 被实体闸门挡在南面。供电 E 保持到实际采样 63.3% 松手，进度归零、未提交、门仍关闭；新 E 完成供电，实际提升超过 3.2 米并徒步通过。先去北环等待超过三秒，未传送清单时不能启动撤离或结算。提前按住 E 走到调度台不受理，原 HUD 提示“松开后重新按住”；新 E 才提交，地图换为撤离目标。正常北环驻留完成后真正结算，一份调度清单，前三回执逐一相同，只解锁 M5；新进程回读通过，主备档 SHA 不变，原 M3 证据档亦不变。首个 headless 预演在成功结算后因数值字典严格比较 JSON 的 1.0 与整型 1 报错，改用单项及 int 检查；非产品修复。
- Godot 4.6.3 Linux/X11 OpenGL Compatibility Mesa llvmpipe。1280×800 实画关键片段以15Hz采样，解码 42 帧（36 个不同原 PNG 字节，其中静止 UI 的采样保留时序），另有结算原帧并入六格对照。看得到撤销、门升、松键提示、调度与结算；地景仍白模，任务文字在亮地景偏淡，不作整体构图、键鼠手柄实操、整局录像、目标 GPU 或正式双平台验收。这次不改玩法/UI 或正式包。
- MP4 SHA-256 `76f8ba7d665c3e99f23c7152ee3ddc06248ad2dc42e0cf10094878568e7af5b6`，六格 `e4fcb02a0db2be162eb8acc2a6ae3840fb33b5eac1106d6275a0540f73b72a5a`，trace `6ac68d5e55a2efa4b12bbef22eea7a03c8c4e16f6ed542b1f49d985778d09dc9`。

## 观测与货运站进行中进度条对比（2026-11-26）
- 基线 `115c31e28dae0abb74c5db084a2ef748de354cf6`。实拍亮、暗地面和供电台各有未填充区域对比不足。尝试把轨道整体压暗，M3 亮地上改善但暗地上从约 2.1:1 降至约 1.3:1，拒绝。最终只调整 M3 观测和 M4 控制台原有 96×2 逻辑像素轨道的两行色值；保持填充、锚点、文字、触发、输入、小地图、背包、菜单和 Ridge 路径不变，不加边框、背板或装饰。
- Godot 4.6.3 Linux X11/llvmpipe，1280×800 原像素，同关同已获得档的独立副本和相同输入。六个 M3、三个 M4 活动帧逐像素差异均仅在原轨道未填充的两行；两张松开归零帧字节相同；两关实际状态轨迹与结算存档数据相同。相对邻域取每列对比更强的一行，M3 三类背景采样的中位约 1.45–2.33:1 → 2.72–4.51:1，M4 供电约 1.35:1 → 3.80:1。只指该进度轨道与邻近背景样本，不代表文字、已填充部分、所有背景/分辨率或硬件验收。
- 放大对照图 SHA-256 `d01e53cad59922c64d0e92448cae3ca37dcb6223f17743f7a1a0899cdeab37c5`；对比数据 `3059e5aeca21c1532e51c98185cdbcb117f4d224d2fe44f3c80c9561c589237c`。未改正式包。

## M5 泄洪渠同局改道及实画结算（2026-11-26）
- 基线 `5a2f8c60a3c9b902e89a84f5818c9b56a1f867df`，核精确运行源/资源/复用测试 263 项。云盘快照未保留上次 M4 实画主备，使用早先 `4dc42f9` 真正逐关操作完成的前四章主备档，已有独立回读及主档 SHA `1305365d1bf14c63b011764f0436e0c4c6709304e51d98fc74ab820f4ef2b46c`，原档主备未动。以独立副本从正常菜单选择第五关、默认人类 `sortie-5`，只用合成正常输入和读状态，未传送或手写存档。
- 同一局东低桥上涨→过流，路标换向西，东桥段落作废；北岸站在出口等待超过三秒也不倒计时。沿西高桥南行不计，返回南端后北行，在真实过流中通过西桥，记录一次后地图只指向北出口，最后驻留时才结算一份水道测线报告。回菜单、重开进程观察到原四回执不动、第五份仅一、只解锁第六关，主备文件 SHA 前后一致。预跑报告结算成功但使用错误的第六关内部 ID，纠正验收字符串后独立回读与完整实画路线通过；未改玩法。
- Godot 4.6.3 Linux/X11 Compatibility llvmpipe，1280×800 游戏实画 32 个 15Hz 采样（28 个不同原文件），四段拼接，非整局或原生硬件验收。六格确认水确实遮到下半身，涨水临界前后主要借 HUD 和地图标记辨认，当前蓝色平面/白模不作最终画面验收。未改水、镜头、任务、UI、发行。
- MP4 SHA-256 `796fde9fd75efa047d42333edd4fda66405b7a20b156f5e962f80f55e4b2401e`，六格 `6e46674cfdcb961545ad76bbc2e6af58cc5058c60756391616bfe0900cc800da`，trace `e5f183aed6584fe5bc9ef0322d97dfd91c3837a9c44b080f4c60496ec4dd07fe`。

## M5 低桥两岸现场信号可读性（2026-11-26）
- 基线 `5204318b9dbc7abd766f34362ca3026f84fecce8`。同机位实画发现南岸灯面受光后退水和过流都接近白，水到湿相尾仍会下降，但低桥仍未重新计入。保留既有灯光材质驱动及三相时钟，只给原有南北灯面加轮廓符号：O 退水、! 上涨、X 过流。符号不是北岸可反向起步的授权。没有改水材质、路线、碰撞、任务、HUD 或存档；无新素材。
- 1280×800 Godot 4.6.3 Linux/X11/llvmpipe，正常菜单和侧岸步行，既有 look 接口只朝向信号。冻结在同帧显示/隐藏符号做 A/B，南北各三相，变化全局均只在灯面。正轴原像素符号高约 12–13px，南岸 ! 仅 2px 宽，保留远距离、其他光线/分辨率待验。六组彩色及灰阶放大检查可区分；过流组在剩约 0.4 秒、可见水面已降低时仍显示 X。首个北岸直线路径碰栏杆作废，北侧独立测试走靠后原地面路线才验完，不改碰撞。
- 无窗口原整关回归与上次实画记录的逐步玩法状态、最终存档数据完全一致。对照 SHA `e6c71d1452b5befc220e24fe314d65670fb4ded9892b98b58abc8a5f94acfa41`，六组像素 `ef6afdda3197cfc5a5eae3b1297fde813bee8fec58a19c605184137e6b6b59d6`，实际画面轨迹 `4f01a72433e142ee156a0bb24958f49c6e1762b6acd8a3b81bd8cb2f3c6c21ac`，候选回归 `3dc9390adae345581c578eb3c6ec29e934b7702121ba572de09789c53303bf5c`。仅这项可读性与路线回归，不是发行或全图美术验收。

## M6 山脊主线双波防守、通关结算与续存（2026-11-26）
- 基线 `d625f5cb2e08115503cf4ef71f0525ede8ceb5a0`，比对精确运行源/资源与测试依赖 263 项；以 M5 实画真实结算主备档副本，经普通前菜单选择山脊。默认人类 `sortie-6` 普通 WASD、E 拾取、5 装备、RMB/LMB；既有看向接口只给摄像机转向模拟输入测试，不干预命中、目标状态或存档。
- 第一波 2、第二波 3 个真实游戏侦察目标，射击累计命中 10、完成 18 秒驻守后只记录防守，北出口才成为有效目标。正常走到出口并驻留，89.4%时仍未结算，完成后实际界面显示「战役主线完成」并付一份中继记录。返回菜单与独立重开保留前五回执不变、六份不同奖励各一；可选干扰源回收解锁但未跑，原M5档、结算主备文件身份不变。
- Godot 4.6.3 Linux X11/llvmpipe，1280×800，26个真实15Hz图像采样（22个不同原始文件）拼成三个短段；另附拾取、两波反馈、驻守结束和结算等六格。敌人和环境仍有白模，非人类实操、音频审核、连续整场、60–120 分钟节奏或 Windows/macOS 发布验收。仅新验收脚本和记录，无生产改动。
- MP4 SHA-256 `a7e84409bcc1178beb65d6292ad111adefebeadc7196064c101b073d3f7a9fd3`，六格 `37c82b5a6eabb2f737f8bb92c5a6e2fc428549b1135d1fabc01189668cdb7bc7`，trace `f17f93199622e1fdef73a6f419e95a8363b5728a2afd518f9cec8ad94277d1b5`。

## 山脊既有步枪原声与同步（2026-11-26）
- 基线 `68300310c8d3de9b503ca908e77fa8763d44fba5`。真正 M5 主备副本从普通菜单进 M6，正常拾取/装备后用现有合成输入与 look 接口完成首波；4 次被接受的射击，弹量 24→20，4 次命中。仅做原声测试，未完本次出击、未付奖励，源档保留，未改引擎、音源、响度或玩法。
- Godot 4.6.3 Linux X11/llvmpipe `--write-movie` 以一个 30Hz 离线时钟同时写游戏画面和 48kHz/16位双声道 Master（原容器 1920×1080）。首个 headless Movie Maker 当场失败、零字节、不作为证据；只采用 GUI 自然退出写完的取样。根据经过确认的 LilMati CC0 原音 WAV 开头80ms作匹配，完整混音恰有4个匹配起点，相关约0.83–0.93、距同一模拟时钟上的耗弹标记约1.5–10.8ms；音源本身含多个波峰，不能当重复播放。原 PCM 峰 -10.31 dBFS，无满幅样本。只验证此段输出、对齐和削波数据，不是实时时延、混音听感、真机或全音效验收。
- 附一段未叠加/归一化的同步 H.264/AAC 观看片，裁取原母带同一时段约3.55秒，1280×720，全解码。成品 SHA `b66db406046fc87dd933a0a2ebcb8be238984b7033ef71cfdb731b81cb707b4e`；原提取 WAV `6993025883a3d244bb751c65d61dca54f4dfc2869577fc05f357c460763956d1`；测量 `3ad8f2e94a4fdb5e51d18e30ae9782747531c2ccedc7e54aae555b0ce2ad0891`，轨迹 `b1fa1488de8b03eb7f85b4a0ab64fc3289150015060b3b7d04d58ea7ae5b342f`。

## 山脊支线正常出击、扫描与仅一次奖励（2026-11-26）
- 基线 `47071d54b111645ada80f3c6af5d9bab22023063`、265 项运行输入和复用测试精确对照。真实六关主备副本从普通菜单选择干扰源回收 Basic 人类 `sortie-7`。空手去北岸时驻留无权结算，返回按原 E 拾取/5 装备。干扰器活着时持 E 不得扫描，确实受 4 次脉冲由1350降到830；普通游戏命中得到3次目标自主记录并停机，短 E 无效、连续保持才能扫描；小地图随真实状态经干扰器→扫描→撤离，未复用主线波次或奖励。北侧驻留完成只付一份干扰源档案，原六关回执逐一相同；独立重开主备档字节不动。另起一个结算副本复玩成功后确有第八回执但金额为空，不会重复付；未取得/虚构额外装备。
- 原测试工具以最后一次射线仍击中当作条件，两次回放报错但实际目标已经收到3次且停机。修正共享测试见证：活目标转停机并对应全部游戏命中增量，而非之后没有命中的射线。旧共享路由同档56步无窗通过，回读 `final_ray_still_on_target=false`；改用共享见证后重演的任务轨迹（排除启动帧号）和最终存档与实际画面版完全一致。无生产逻辑、音源、镜头或UI改动。
- Godot 4.6.3 Linux/X11 llvmpipe，1280×800 游戏画面，29 帧 15Hz 三段拼接（25 个不同原文件）和六格原画摘样。扫描的俯视来自测试 look，不代表默认相机；白模仍在，非整场、实际设备或发布验收。MP4 SHA `0623b6251e980a8f26cc8d8bdd6e29c13c9d50b80eea31b5d4eb6cefd312c363`，六格 `7d571c67db754c6581e565664434df834806edf1bccf96993448efb99331b8ae`，实画轨迹 `78afc8dfb6a8fa6681f7ddae046a9128fb60e36c3bea466c769692841023d30b`，复玩 `7729875c58227c2d4af1b4a53697d453aeb39996a072c9e946fa01feb96ae754`。


## 山脊两波移动机体的外形区分（2026-11-26）
- 基线 `cd6154a25f778f3076436109888ffce66ed43809`。复原的 264 个运行与实际路由文件逐一核对 Git blob；从 `736bdf0` 以前经正常合成输入完成的 M5 东岸复验档复制主备（主档 SHA-256 `ee8de08b2d2dec1ffe737806a0e15abcf9164df3b1af88e2276c44196289b449`），未写源档。
- 山脊主线两波原来使用同一方形外壳。第 1 波改细身和短天线，第 2 波改厚肩和宽胸甲；原生六边锥台局部组合，无新增外部素材。保留共同的胶囊、基础生命、攻击预警灯状态、倒下呈现、行为、玩家设置及两波计数。其他松林及山脊支线增援保留原外壳；这不是新增行为种类或新动画。
- Godot 4.6.3 Linux/X11 OpenGL Compatibility llvmpipe，1280×800，合成普通输入从主菜单进入真实第六关；既有 look 测试接口仅转镜头。两波均在同机位和实际活体姿态对照，摄像机、碰撞轮廓、生命值、层和遮罩记录前后相同。两边都跑完两波 2+3、实际 10 次命中、18 秒防守、北撤离与唯一奖励；去掉进程帧序号的任务轨迹一致、完整结算档资料一致。独立无图无窗复测前后状态一致；候选真实受击失败、无报酬、回菜单正常重试 28 项检查通过。云图驱动有 VSync 提示，未作硬件性能或正式平台包验收。
- 对照图 SHA-256 `cdec5f22236955bc9a01845b71f11aceb2c2baa12c6546550c2a4c3138c51212`，全画幅图 `be29eb5ca3eb36f5c113302793c5d485913fbde254a7e9680dd40d86dc4ef56d`；姿态记录 `345edc4a03e28d66c9b76b547dde02aa743fef3df0724b634a0752361e8f3d96`。这是可从肩后视角辨识的临时游戏模型，地图仍有明显白模，未验最终模型材质、连续失败/重试录像、完整动画或 Windows/macOS。

## 山脊移动机体颈座与判定一致性（2026-11-26）
- 基线 `10bc7374df1a56a68104de5b1abe363ddee51471`。双波实际活体在正常 M6 入口到场，用合成输入和既有镜头 look 接口，目标局部 0.94m 胸口作对照，1.20m 中央颈缝作只读诊断。原两波此处物理世界相机射线与实际发射点射线均识别目标，但对应穿过中心的线段没有交可见外壳三角形；不是对单发散布的结果。补一个局部颈座显示网格，保持原命中胶囊、AI、材质体系、枪械和 UI 不变。两波头胸轮廓区分保留；不修改其他原标准外壳。
- Godot 4.6.3 Linux/X11 llvmpipe 1280×800 同机位实际前后两波，双方相机位置、发射点、姿态一致；补件后同一诊断射线覆盖可见颈座，胸口对照不变。独立真实 LMB 跑完两波、18 秒和撤离，前后图形 44 步逐项同值且正常结算，无窗 42 步逐项同值。只验这两处截面、代表性走位和结算，不泛化全面命中包络、完整录像或平台验收。
- 放大对照 SHA-256 `4b1cd50b31d4612a7df9c59b3a8e2ea9edcf358a7b19fcb28567d7758ee8e89f`；前后图形同一状态轨迹 SHA-256 `ef2ea7fa9aab7fc9ace81be419a4487f8162f9fa4e52360a8861a8d229e87cf8`。

## 山脊关实际失败到重新出击的连续游戏画面（2026-11-26）
- 精确基线 `2bfa296b03bc544e61f1d128e99b5be61eb18bcd`，263 项运行时与路由依赖按 Git blob 核对。正常游戏入口，用早期真实完成前五关的主备副本、默认人类和合成正常键鼠。15 次现场目标脉冲令生命 1350→0，失败结算未给奖励，“返回主菜单”后正常选同一关。新 sortie-7 恢复 1350，敌人、波次、计时和交互归零；提交前五真实回执未被改写，实际盘中仍有旧 sortie-6 的失败无奖回执。新出击仅验复位，没有玩完。
- 第一轮真实游戏失败重试通过，但采集 18 秒上限在生命仍为 210 时已截断，舍弃该组作为视频。第二轮只在最后 20 点生命时启动采样，固定 30 process Hz 每三步取一张真实渲染的原图，每两张索引严格差 3 步。Godot 4.6.3/Linux X11 llvmpipe、1280×800，71 帧（53 个不同 PNG）、10fps、7.10 秒，一镜无剪接，包含最后受击、失败无奖、菜单选关及实际加载、复位出生，不是从部署开始的整局录像、原生操控、设备性能或双平台发布验收。MP4 已全解码；无音轨，本轮不作听审。未修改运行时、界面、外壳或发行包。
- MP4 SHA-256 `eba5bcbebcbc79b703f5036f9037a7960b0760bfa6c5ed75741ee3413f47bff6`，四格 `cf3eb80e982deeaeb57ef509b48440eb01f46d20154a742f3b0f4d2144a564c0`，逐帧状态 `04786e3c8f0d5fe8f90c519b1d96629e4ae752c40b8811c5411351ecd1fbb808`，路线回执 `dc0937a98a8860d6ca5c80fcdd59b086a7f1489ded0aa1b8f75f347483e46681`。

## 山脊正常失败、同进程重试到成功（2026-11-26）
- `7e36e29235f8ca69f959ba4d1efe79763b8678cb`：沿已有自然失败输入链跑到无奖失败，使用真实返回和菜单重新部署，保留进程和新出击，不重开失败录像的档。真实拾取、装备、击倒两波、守满 18 秒并走入北侧撤离。复用已有两回执断言只在新出击后切换测试模式，没有安装写档故障。第六回执保留失败无奖，第七回执成功仅一份山脊记录，原五份逐条相同。Godot 4.6.3 云 Linux headless 合成输入 64 步；重开回读 3 步，主备字节均不变。未录图、不验原生操作、全局手感或发布包；没有运行时改动。
- 路线 `b112339ed8a3f2b50f295d13427e4d9bbeeecd08380fec43d59aceb874f6e993`；独立重开 `a95c863199895f554a24b78620d6b200978f9786f4af5649363cd40479d09924`。

## 山脊支线原场景掩体反制（2026-11-26）
- 基线 `8940498a25b2bca9684ab8aac1c0ba3c007d6a17`，265 项运行与依赖逐个核对。原有通过前六关的主备副本（主档 `0fc84d022b7ba1d80ec1c23f52b2479b62a5c05fcca71e740c58acda6f8dc0a2`），普通主菜单和 Basic 人类，合成 WASD 从北绕过桅杆基座再到原 Cover2，先用常规镜头仅朝向干扰器，再不切镜头。早探南侧路线触发了另一个观察者的增援并在掩体处被推开，不应算干扰器穿掩体；第一次北侧直穿撞桅杆基座，两条废路线未作为证据。
- 正式观察同一段内两次露出蓄能到0.30秒，隔着实体 Cover2 时仍在攻击距离内（约5.11m vs 6.4m），物理查询识别该掩体，蓄能清零、环消失；再次露出时重新出现。录像期间干扰器脉冲计数 1 不增（第一下发生在此前的靠近路线）、生命1220不变；无结算、目标或仓库奖励变更。云无窗口与实际图形两轮均走通35步。这轮不是通完支线或重新验原生设备。
- Godot 4.6.3 Linux X11/llvmpipe，1280×800，51张不同原采样，按10Hz连续5.1秒，无拼接、无音轨，抽取三关键帧并全解码。实际画面能辨出蓄能环开关；既有亮地/天空的小目标文字仍偏淡，不作全 UI 验收。只添加验收脚本、证据，不改玩法、敌人、地图、UI 或发行包。
- MP4 `201f3e1643e02d87715b543b480a1a83b5a8bbce13c006d93fd16aa346be4e97`；三格 `5ee56981131583fce4125a9a140046ff0a4f0043652cbe6916e6af7a0fe4ee9f`；逐帧轨迹 `3bf3623d8eba98d3f924ad256de32155dec275b153152a18587249445abbf781`；回执 `a75da0c6c147d42903411dfe5a0c130b07e6a11cb65299a23e0fd585a691fb61`。

## 小地图三种图标的素材来源清理（2026-11-26）
- 基线 `8a14144c401c423106bddf31c3cafd6220e3e42e`。用原生小几何取代原参考图切出的物资红标、控制台／其他任务白标、撤离白标，保留原10px位置、配色分类、目标圈、地图地形、状态数据，不添加装饰。旧图和署名保留研究用途，Linux／Windows／macOS 三个 all_resources 预设明确排除三份参考 PNG。背包仍依赖 reference-atlas.jpg，未排除，不据此宣称发布许可完结。
- 固定 QA 工位是真实训练场渲染，不是完整路线。Godot 4.6.3 云 Linux X11 llvmpipe 1280×720 三次同机位对照，目标 ID／类别／位置逐一一致，每对分别仅在原标记附近改变227、274、216个像素，区域外零变化。原和候选各42项无窗口现场仪表测试全通过。PNG `b856258dd5c7a14aa6f2406235e7869dda46b7e2c6df0e7c8a5610e6fa60c956`。
- 实际用三预设生成未发布的 Godot ZIP 资源包并检查全部 CRC。旧 Linux 304项包含三项 import remap 和三纹理；新三份各298项，六条均不在，仍含 atlas remap 与纹理。三个候选 ZIP SHA-256 一致 `b0c9d846d4db5ca0008c67ec420163af85d0a134ee6f4ce003032da9bcd55589`；隔离无工程目录 Linux headless `--main-pack` 启动25帧正常退出。这里核的是资源导出和加载，并非 Windows/macOS 原生可执行包、签名、跨设备实机或完整上线验收。

## 山脊信号旁支：折光扇／晨星脉冲器游戏画面 (2026-11-26)
- 开发基线 `82262d88339da940036eabf788c1a233e240e5ff`。云 Godot 4.6.3 stable Linux X11 OpenGL Compatibility/llvmpipe。分别用真实六关结算副本进入普通菜单、默认人类 Basic 旁支；仅原交互（合成 WASD/E/Tab/点击/鼠标及既有镜头朝向接口），无传送、直接伤害或伪造发奖。主/备种子 SHA-256 `0fc84d022b7ba1d80ec1c23f52b2479b62a5c05fcca71e740c58acda6f8dc0a2` / `ee67a647c0c38b7c21f4e4819f89c2b245955ac39512fdbf46842575abbf2125`。
- 独立脚本 `tools/campaign/capture_ridge_prism.gd` (`--mode=clear`) 与 `tools/campaign/capture_ridge_pulse.gd` (`--mode=damage`)，各自 `--fixed-fps 60 --resolution 1280x800 --audio-driver Dummy --rendering-method gl_compatibility`，脚本参数 `--evidence=<output>/route.json --visual-dir=<output>`，已存在空目录，分离数据。每四进程步记录一张，原始 PNG 分别 16/25 张且均不重复，生成两个无剪无音实际片段并整段解码。无窗 44/43 步、云原生窗口 45/44 步无失败，VSync 切换不受软件驱动支持，不作为性能。有按步的受击者累计/生命与 HUD 弹数证据，不把特效当命中。
- 折光扇一次触发、消耗一枚（3→2、备用9），真实干扰装置与旁支观察者各接受一次（190→135、125→70）。此新画面仅两目标都无遮挡的路径，不外推掩体。晨星需蓄力，初击只作用干扰装置（190→90，5→4、备用15），另一目标未受击。其后二次按住关闭装置、R 打断新一轮蓄力、装填完成只转移两枚到5/13且继续按键不泄漏发射；未领取档案，本轮不做整局撤离结算。
- 已目视发现：左上「训练命中 · -130」出现在真实敌人对玩家扣血的旁支战斗，与玩家打出的100不能混读；源码 `receive_attack` 同时供训练场和剧情敌人，待针对性文案修复。亮背景下旧提示和折光效果较淡，白模未作美术验收。仅加 QA 与记录，无运行时、主分支、旧版本或发布包变更。
- 交付片段 SHA-256：折光扇 `8741d606d8dbc4b0cac2d0989deb35717d6ef88b70e861099325d9903efddc7f`；晨星 `c070a32b1088b2f755f21d45eba65c8402eac99f71a77611cb91e56a954103ce`。

## 区分实战受伤与训练命中 (2026-11-26)
- 以 `2c87650987c8c06d4019d1161bc552042df5c86d` 为基线。共享入伤接口默认「受到伤害」，只有训练陪练的实际击打显式保留「训练命中」。保留伤害计算与信号顺序、格挡、硬直、失败界面、布局、字体和物理。
- 同档同路、云 Godot 4.6.3 Linux X11/llvmpipe 1280×800，真实旁支扣血为玩家受到130，同一测试打出的100是另一笔。新旧25个采样的弹量/蓄力/命中/敌血记录相同（只排除绝对进程帧号）。三对重点帧像素差471/468/470，全部在 (40,93)–(83,104) 文字行内，其他像素一致。重新跑完完整原 `--mode=damage` 链，云实画44步、无窗43步均通过；软件渲染不证明平台或性能。
- `tests/test_incoming_hit_feedback.gd` 无窗9项：固定站位、T启动真实训练击打，扣100且原训练提示保留；显式盾/伤害夹具验证原吸收与格挡文案、默认入伤数值与文案。M6普通入口5关真档副本，敌方15次命中让玩家血量1350→0，失败不发奖，回菜单重选才恢复满血且波次/时间归零，无窗28步；未改死亡消息顺序，非死亡画面验收。旧宽泛近战套件因旧双手动作/旧伤害键等失败中断，不计通过，也不为这次文案扩大范围。
- 证据图前后 SHA-256 `a5533831bd17f4f650b9b98b0f7405b0f071a0bcf681a9ee15d1bd48e7c8bf87`；改后全幅 `2a4e38671a724ff37e7964a2eead6973f9e45e54ed060cca595c092911de5a62`。

## 背包素材溯源：四行示例货币图标 (2026-11-26)
- 基线 `f94e72000a01f354b8fd675a2d15424fa977eb52`，比对260项运行源码、素材和导出设置。四行原位共12个旧货币裁片换为引擎几何绘制的三色叠币，不复制参考图像像素，原24×23设计框、示例文案、布局、字体和输入保持，不新增货币系统或背景。
- 同场训练地图，合成标准Tab打开并真实暂停，Godot 4.6.3 Linux X11/llvmpipe 的1280×720、1280×800前后两对游戏PNG。每对仅12个图标框内共1656像素变化，框外0；四行所有12标签和12图标框相同，23个样本条目的格子、尺寸、数量不变。测试 `test_inventory_currency_art.gd` 的四个无窗和四个带窗口进程全部正常退出（仅常见VSync软件驱动警告）；无GPU/原生Windows/macOS、正式包或完整分辨率验收之结论。
- 尚未排除 `reference-atlas.jpg`：Ruby/Aqua展示槽和23个网格示例仍引用，拖动预览沿用该图；生产的实际护甲、武器、任务物资另有原生绘制。图标这一组移除了对参考图的读取，未改导出清单，不能把本轮称为所有发行许可解决。对照PNG SHA-256 `633e6148e4c97341a866ba85d6730114d11d8ae75851b3094c654d1c1bf6fd0d`；改后800原画幅 `ff5e115365aaeba303336c706b81ab0d563d54c97fd3b7c047dd8e83a09c180a`。

## 背包素材溯源：红蓝展示戒指 (2026-11-26)
- 基线 `c89258c630ff58bc27c68e825be2abde44691bf3`。Ruby/Aqua 两个示例展示槽由旧参考裁片换为有透明边缘的自绘金环、刻面红石/青石，只针对展示，原按钮、标签、坐标、字体、提示、原9实际护甲槽及2实际武器槽保留，没加装备效果。
- 同一真实训练场 Tab（合成输入）打开背包，用 Godot 4.6.3 Linux X11/llvmpipe 完成1280×720和1280×800前后；每组两戒指槽各650像素变更，两框外0。四无窗四带窗口测试通过。两个按钮用 signal 夹具确认仍只显示原示例说明且游戏状态不变；不声称真实鼠标点按或新硬件验收。对照 SHA-256 `6643105235419943ba4869473f80810e3957a8f294c74ab508f17484b599abfd`。
- `reference-atlas.jpg` 现仍用于23个种入格子物品及其被拖动的半透明预览，未改导出。下一批按不可变种入身份区分，区分同名 Moonflower，保原尺寸/占格/拖动不改名；通过后才审计三个桌面资源导出及旧 atlas/remap。未发行。


## 背包素材溯源：示例格、拖拽和三平台资源排除 (2026-11-26)
- 基线 `1e93b2d22c7ea08ad532e077557790ed7ce862af`，260项运行时、素材和预设核对。23个示例物品由独立透明矢量绘制，同名月花各有固定身份，共用静态/0.82半透明拖拽纹理，保占格、数量、布局及交互；原图内嵌的42/10/100/1000/35/2改由真实示例数量绘制。不改实际装备、任务物资、存档或生产战斗。
- Godot 4.6.3 Linux X11/llvmpipe 云实画：1280×720/800各旧28、新70断言正常退出；无窗同两分辨率各旧22、新64。合成Tab和鼠标通过真实GUI，2×3斧头放入及无效回退、1×1月花放入及重开保留、持有帧同纹理。未拖时同场对照各39,600像素变化，旧物品格外0。不是原生双平台或物理设备。图片 SHA-256 `5a7850e89b8ece2b684eb1992c14f2d5397c85f2f2c80026ba139a3e6320ee39`，完整画面 `81b05aabe0cf06bc1e6a818cc7d153562f5e6e9db5376ff8a478fda8f33e2ae9`。
- 三预设仅导出资源 ZIP，298条/CRC正常，同 SHA-256 `dba82036745204f72d5df8d209523d4680038d109aff99dc3008e8b46750f475`；7项老预览及对应源/导入/remap均不入包，两份现行UI脚本入包。更新独立PCK审核，从要求旧引用改为拒绝旧预览；实际Linux PCK 298条、8个必要路径、7预览缺席通过。无源目录Linux ZIP无窗启动正常退出；未跑完整Linux发布执行器，更未打包发行或验收 Windows/macOS 原生可执行文件。旧图仍在历史源，继续保留许可限制，不能据此推断整个项目已可发行。


## 训练场 1.5 m 攀爬三视角复验 (2026-11-26)
- 生产基线 `225069ae163b29a5ffb1d77ce3b67bbbb09f2a73`，261 个运行/素材/预设路径的 Git blob 一致。仅新增 `tests/qa_mantle_training_capture.gd` 及本记录，无角色、飞行/攀爬、相机、地图或动画代码改动。默认人类、core CC0 动画，直接实例化正式 Training 场景，从原出生点实走，绕东矮墙西侧后沿平台正面用 W + 空格，不传送、不搜帧、不改地形。
- 无窗路线和三次带窗口独立采样的状态和胶囊轨迹一致：第413帧入 MANTLE，第480帧回 GROUND，上到 y=1.5009 m。正常肩后与两侧诊断分别为云 Linux X11/llvmpipe 1280×800，每两模拟帧采一次，61帧皆不同；肩后视频 2.033 秒、30采样帧/秒、全解码、无剪、无音轨，不是实时硬件帧率、手操或平台成品。
- 约 +0.25 到 +0.28 秒左手腕从面前掠过，左侧清楚看到投影重叠；+0.283 秒最终骨骼缓存的手腕—Head 骨点距离约 0.128 m，不是网格最小距离。两个角度仍不足以证明或否定网格相交；还需面—指/掌的实际皮肤表面距离检查，保持动画未修/未验。机械壳、楼梯、其他高度、相机抖动专项仍不在本验证范围。
- 肩后原画幅 MP4 SHA-256 `814796789019b2492014ed2189a416a7830e7b176437bcd0ffd916d61527dff6`；三视角对照 PNG `2073de01780e029e0d714ee46fe63478672779d0165fae0a28f7559a259ab39b`。


## 默认人类 core 攀爬：左手避脸 (2026-11-26)
- 基线 `a6e9d45c9d3cb9851a72e23779c53610d1f6593b`，261 个运行/素材/预设 Git blob 匹配。训练场原出生点 W/D/W 绕矮墙，W + 空格翻 1.5 m 台，Godot 4.6.3，默认人类 core，不传送。使用原人类外皮 `SuperHero_Male` surface 0 的 5,267 个顶点/9,098 个三角形、逆绑定及每帧最终骨骼线性蒙皮。按手掌/指、前臂、头、颈的权重分组；0.4/0.5/0.7 三门限，双向非共面边—三角内部判定，独立命中/分离控制通过，不以腕骨距离冒充交叉。
- 71 个 60 Hz 最终姿态前后对照：原有 10 个样本（约 +0.233 到 +0.383 秒）左掌/指与头网格发生非共面相交，修后所采样 0；颈组最早相交也移除。原左右诊断源与无图形时间线对齐。云帧更新信号内读取的引擎 mesh bake 实际滞后一帧，正确对齐后左侧窗口前后 22/25 个连续配对、逐顶点最大约 0.070 mm，非同时帧比较；活动模型无 blend shape。不能证明所有连续时间、完整包含或共面、其他高度/皮肤均不相交。
- 修改限默认人类 core MANTLE 的左手：触台前从下颌外侧绕过、在落掌前回到原 IK 锚点；调整手掌/手指朝向，保朝向平滑衰减，不改右手/躯干/足姿/胶囊/地图/按键。71 个样本物理轨迹、动画起止帧、触台标记及锁定掌位保持（左腕已接触误差 <0.5 mm），其他骨矩阵及根一致；同一方盒机器外观 71 样本前后相同。推箱原双手 8/8、原装备移动套件 340/340；较长独立双持套件未完成，不计通过。
- 以前置局部台面体积回归拦截第一方向候选的厘米级新穿台；最终没有新增 >2 mm 的手部入台样本。旧左手收回阶段约 +0.57 到 +0.72 秒入台（最深已采顶点约 10.5 cm）原样保留，是独立待修，不能宣布全部攀爬完成。
- 最终同路线云 Linux X11/llvmpipe 左侧前后和原肩后，1280×800，每路 61 唯一帧，正常肩后 2.033 秒、30 Hz 采样，无剪无声、全解码。不是硬件帧率、手操或平台包；本轮未提交主分支或发布。
- 肩后 MP4 SHA-256 `1b1edc97915b95b53092dc32c8240cf86a81beb93dfbf211ffa1d0063c4cf921`；同机位对照 PNG `46321877a5c7ea439cf0973d603270d3ee911c2f408a1f9d37913cf2bf4ac808`。


## 默认人类 core 攀爬：左手松台收回 (2026-11-26)
- 基线 `3d6f5d5a3040c6c444ef16a5f8e5f887254c1abf`，261 个运行资源全匹配；同一原出生点、路线、1.5 m 训练台。只改 `character_animator.gd` 已验证的人类 core MANTLE：松手后指尖抬过台沿，再随原腕回收；原避脸、支撑贴台、控制器、腕部坐标、手肘、脚和躯干不动，不适用于未验其他外观或 extras 动画。
- 临时只读插桩：最深旧样本 +0.700 s，原始与约束后腕目标高度 1.555 m，平滑与最终腕 1.544 m，台面约 1.50 m；两阶段腕仍在台面之上，是掌/指蒙皮进入而非腕目标穿台。细分三角面测试保留 +0.23–0.38 s 避脸结果。71 个姿态中只有 14 个已松手帧（+0.617–0.833 s）左掌/指骨改变；全程腕位置、接触标记、右手、脚/躯干及胶囊轨迹相等。皮肤最深采样顶点入原训练台 104.75 mm → 2.94 mm；大于 2 mm 的 10 → 4 帧，最多 825 → 1 个顶点，四帧残余在最初松手前后且未增加，不称零接触或全角色实测。
- 最终版云 Linux X11/llvmpipe 1280×800，原左侧与修后左侧/普通肩后同路，413 入攀爬、480 回地面，台顶 y1.5009；2.033 s、61 帧肩后片全解码、无剪无音。原姿态 bake 配滞后一帧预检不变。推箱 8/8，装备移动 340/340；新增 `tests/qa_mantle_release_compare.py` 定位保护范围。
- 肩后 SHA-256 `bcb9fed5f9b9ae8fd50777d7aec8a7495fe93a2e31cb0d59aa682d0dca04e2f6`；修复前后同机位 PNG `8ae2cb202f1be6a8ff9763a1bc8863361b89ac8603b8ab2bbbebff2013de604f`。不是玩家硬件试玩、完整攀爬/阶梯验收或发布。


## 背包底部操作提示可读性 (2026-11-26)
- 基线 `e2f257926806c6e6a6d4c25afd0b1f176138fc59`，261 个运行/资源/预设 blob 对齐。只改原背包底部现有提示文字、字号 17→22、提高文字明度并加 2 设计像素的字形窄描边；提示矩形、字体资源、网格、半透明视觉和交互原样，不添加暗条/框或重做 UI。
- 常态说明区分右键转移普通物品与装备武器，不再显示过期的 4 类武器计数；装备反馈进一步区分双击武器格与右键装备槽。保留真实任务、电池、生命/体力及示例标记；非本轮新武器功能。
- Godot 4.6.3 云 Linux X11/llvmpipe，原训练场与实际正常菜单选松林、走到原位 E 拾取物资 A，Tab 打开背包，Esc 返回；1280×720/800 各基线候选使用相同输入，核真物资 0/2 或 1/2、同电量/生命/体力与原位置、不做结算。暂态图只用反馈文本夹具，不宣称该图触发真实换装。常态字体测宽 1509/2264 设计像素，无溢出；无窗 8 组、原文真值 21、护甲布局、拖拽关闭 10、网格样本 64；未使用个人设备或运行发布流程。
- 4 对常态实画分别 5073、5149、5111、5103 个像素改动，全部局限到原提示条文字区域；提示条外 0。训练夹具两对 2464/2499、区域外 0。森林慢速画帧超过短反馈壁钟有效期，不计作反馈实画；保留该句式的无窗布局与行为核查。对照图 SHA-256 `a599dc4fdf0d0f702bab96f4f26e438d15597d67404be47f87e6d530c582d697`，新版松林原幅 `e8405305a5e65032af94dc81917265aefa93bee19d7957b5a43938b8f359b80c`。


## 装备成功提示：真实右键复验 (2026-11-26)
- 基线 `f8d81ffb369594bfa4e7611059e2caac1936c265`，261 个运行资源核源。实际训练场从普通菜单进入，由原出生点走到既有步枪并按住 E；Tab 开真实背包后，合成右键点实际武器格。旧版已正常装入主手，提示只报枪名；候选仅把成功文案与近战统一为「训练步枪 · 已装备」，不改拾取/装备判断、弹量、失败提示、格式布局或关闭计时。
- 旧新无窗各9、一对1280×800云 Linux X11/llvmpipe 实画各12项通过，验证主手变更、两处同一提示、Tab返回实际游戏、3.2秒壁钟后恢复原背包提示。不是调用假文案或直接装备信号。背包与游戏实际提示前后各2578/344像素改变，提示区外0。原舞台、角色、武器和主手状态未变。实画对照 SHA-256 `e55186ef4241f7790133557c0702f13a2b8f87f017c9620010d5a5b10a6c7cc1`；未使用个人设备或发布。


## 训练场原楼梯：上下行实画和脚面诊断 (2026-11-27)
- 基线 `e3ed588168616b29ac49cc6737de7b43a11c0446`，261 个运行/依赖 blob 对齐。普通训练菜单→原出生点→合成 WASD 绕西侧到原 AccessStep→W 上、S 下，未传送或使用跳跃/攀爬；6 个 25 cm 台阶原样。相机保持原游戏跟随视角，下行转身面对原相机。3 组真实路由（无窗口、无窗口姿态探针、云成像）196 个记录的胶囊/相机位置、动作状态一致，95 上/101 下，全部 GROUND；落地高度 1.5009 → 0.0009 m。
- 在该 60 Hz 采样中，镜头垂直相邻差上/下最大约 40.1/39.2 mm，离散二阶相邻差约 8.4 mm；原图未观察到胶囊 25 cm 的阶梯位移原样传到镜头。不代表其他方向、速度、原生设备或硬件 FPS。
- 现有人类实际脚皮肤（各 400 个足/脚掌骨影响过半顶点）的逆绑定 + 最终骨骼线性蒙皮：对照原楼梯各自实体盒，最深已采点上行左 52.7 mm / 右 63.8 mm、下行左 30.3 mm / 右 36.4 mm；是顶点在步级盒内的采样量，不等连续表面交点或网格重叠体积。隔离加入脚尖/脚跟探针，把上行右脚峰值缩到 23.2 mm，但该脚最大垂直二阶差从 152.3 加到 172.6 mm，下行右脚仍 36.4 mm；提前预测的另一方案仍未消除该回归。未把候选合入生产，不以更明显抬脚换少穿入。
- 只提交复跑路由、诊断和记录。云 Linux Godot 4.6.3 X11/llvmpipe，原画幅 1280×800、逐三模拟采一次、66 个不同原 PNG，3.30 s、20 Hz 无剪无音全解码，MP4 SHA-256 `a1a35e5537507477509a1e4991519c0c63e9074d6669c62aab702ed81fedaa8a`。非玩家手操、已修或发布。

### Training stair ascent anticipates the tread lip

- The menu-to-Training route walks up and down the same six authored steps with 196 matched pose samples. The isolated baseline trace found no late ankle or ball correction in these samples. At the worst right ascent frame the first solve was about 110 mm from the requested ankle target, and the existing ball probe was still on the lower tread; the worst left ascent sample hit its target with no late clamp and still intersected the higher lip. This is not a camera defect or solely a reach defect. The penetration analyzer now uses exposed surfaces of the staircase and landing union (eight analytic controls); internal seams do not shorten measured depths. Prior results on this route remain unchanged.
- Use three short, progressively weaker lookahead samples per eligible foot to detect a raised, level supporting surface. Smooth the visual lift into the original solve without feeding it back into pelvis or pins. No changes to camera, controller, collision, terrain, animation sources, equipment, or UI. Both stair ascent foot-mesh peaks improved (left 52.7 → 35.7 mm, right 63.8 → 33.9 mm), with no newly deeper sampled frame beyond rounding; maximum ankle vertical second difference decreased (left 138.3 → 124.1 mm, right 152.3 → 140.4 mm, at 60 fixed steps/s). Measured descent peaks remain 30.3 / 36.4 mm. The jog fixture retained its original continuity thresholds; its left calf 3D second-difference peak increased 10.8 mm, while right calf decreased 42.1 mm. No performance claim.
- Unmodified-route Godot 4.6.3 Linux X11/llvmpipe actual 1280×800: camera, root, capsule path, stance and grounded state identical across 196 samples. Clean build and isolated instrumented run produce byte-identical 66 captured images. Side-by-side comparison plays the raw capture sequences, 3.30 s, 66 decoded frames, left before/right after, no audio. SHA-256 `05700bdea14f9e6f4d28573b7abfd3bb743856ff859b01f4066f9c10156bde37`. Independent old/new cloud headless fixtures: walk/jog stair 8/8 each, crate hand contact 8/8 each, armed traversal 340/340 each. No physical input/target hardware or package acceptance. Descent heel/sole clearance, other stairs and appearances are not closed by this change.

### Training stair descent releases the rear sole around the held forefoot

- The previous uphill change is unchanged. The right foot's deepest default-human skin vertex on descent crossed into the departing upper tread (sample 159, 36.377 mm); the left frame 142 is instead a forward-sole contact on the current tread. The two are not the same defect.
- For level split-height support only, ease a bounded foot pitch around the existing forefoot, verify leg reach, and revert if the forefoot pin would move. The condition uses existing rays and a height/foot-span gate; no camera, controller, collision, floor, lock state, equipment, or UI changes. The broad variant that increased ankle/knee displacement differences was rejected. The final patch changes the right leg in eight route samples. Right downhill skin peak 36.38 → 29.05 mm, summed vertex-samples over 10 mm 160 → 90, no frame has a greater tested maximum; unchanged uphill and left downhill. Forefoot and other unchanged-joint deviation <2 micrometres. Whole downhill right ankle second-difference peak 101.81 mm unchanged at 60 steps/s, though an affected local window rises at most 6.8 mm; not a global motion-quality or performance claim. Left forward sole and residual right overlap remain open.
- Rebuilt baseline 261 exact tracked runtime paths from `76479c6`, candidate changes only FootIK. Godot 4.6.3 actual cloud X11/llvmpipe 1280×800, normal menu/Training synthetic WASD; matched pose, root, capsule, stance, camera across 196 steps. Of 66 captured image pairs, only two differ (feet/lower leg and nearby shadow). Continuous before/after comparison 3.30 s, no audio, 66 decoded frames; SHA-256 `3e65b37ec103433dcfa8dd972e3e40751f3bc56423809b469199d076de07d916`. Old/new independent no-window stair walk/jog 8/8, push hand contact 8/8, armed traversal 340/340 each. No native devices/packages or all-stair acceptance.

### Continuous in-game view from M1 extraction into the live M2 camp

- On source `d2f33169fa356dfcbdfaee555d0b69527cd74eb0`, the existing normal first-two route runs from a blank isolated profile through both actual menus and Pine missions with synthetic WASD/E and mouse clicks. No teleport, objective API or in-test save writes. M1 physically completes extraction, shows the normal success panel with one recovery token and the M2 unlock, uses Return, selects M2, and spawns at camp with its real relay objective in a fresh sortie under the same game process. Old M1 receipt and stash remain intact when M2 begins. The full test then plays through the relay, picks up the record and returns to camp for the second settlement, which pays one record. Both receipts persist on a fresh headless read; M3 unlocked; primary and backup bytes unchanged by reading. Rebuilt and checked 261 runtime paths plus three route dependency blobs.
- The attached view is only the transition: actual Godot 4.6.3 Linux X11/llvmpipe, 1280×720, one uninterrupted sequence of 58 frames on every sixth fixed 60 Hz process step (33 distinct PNGs), 5.80 seconds at 10 sampled fps, silent, fully decoded. It begins at 67.1% of M1's real withdrawal and ends at the live M2 camp. It does not show all of M1 or M2, and is not real-time platform or performance evidence. Early broader capture hit the cloud timeout and was not used. Final 68/68 X11, 67/67 headless, and 4/4 fresh process read. MP4 SHA-256 `d7ea3d2eab3b994dd2885fa701cc21e85d489ceb2811eed9d3908bc3435c74c4`.

### Continuous M2 settlement and opening of M3 survey

- Exact source `5e3fadcb07deff112c1abd232df35b9dcf426c8f`: 261 runtime files and five route dependencies verified. Blank isolated profile, actual menus and synthetic keyboard/mouse, no teleport, save injection or direct objective advancement. M2 physically exits, settles one relay record, unlocks M3, returns, and opens the third sortie at camp under the same game process. M3 uses the same Pine scene but the actual HUD says “靠近东坡观测点，持续对准记录”. At this spawn the nearby rifle has priority in the interaction prompt. The separate later screenshot shows the real south survey station and partial optical hold; it is not spliced into the handoff clip. Continued normal completion settles one survey report and unlocks Depot. Visual 110/110, exact-script prior headless 108/108, fresh read of visual save 4/4 with unchanged primary and backup, each earlier award preserved once.
- Godot 4.6.3 Linux cloud X11/llvmpipe, source render 1280×720. Continuous clip begins at 67.08% of active M2 exit and ends after one second of live M3 camp. 56 consecutive captures every sixth fixed 60 Hz step; 31 distinct PNGs; 5.6 seconds at 10 sampled fps, silent and fully decoded. MP4 SHA-256 `5ec389e42609a1527b88862321a25fb4fd76ce9a00d78f5454acc6ab80555f10`; separate Focus PNG `fa5d072af6af847f3ccc138c76a14c745fcca5055dc84ee6f2b3876fe944b324`. Not a full campaign or native platform run.
- New visual follow-up: sample indices 46–47 (engine ticks 9933/9939) show a brief outward arm pose just after M3 opens; preceding and following observed frames do not look like the peak. No animation fix claimed. Confirm with narrowly spaced cloud frames and actual animation/IK state before modifying; preserve startup input, scene authority and all existing animation. Synthetic sampling is not a physical-controller check.

### Pine deployment keeps a normal stance through the initial ground settle

- The brief outward arm pose appears in the normal M1, M2 and M3 Pine entry traces, not just survey. The existing validated spawn starts 8 cm above its ground reference; the capsule physically settles at 1.8 m/s, but the animation tree was still fading toward air after grounded contact. With an explicit presentation-only window from the initial Pine spawn, retain the ground pose through this small settle, and do not play the tiny first landing overlay. The window is bounded in time, speed and displacement, clears on real jump or landing, and is not installed by general teleport, respawn, other maps or ledges. No change to controller, spawn placement, camera, terrain, collision, tasks, UI or animation clips.
- Cloud Godot 4.6.3 normal-render X11/llvmpipe paired M3 entry: 24 consecutive 1280×720 original images before/after, normal drawing during the sampled burst (not force_draw). The trace pairs each peak pixel with its finalized skeleton sample. At 60 fixed steps the initial 19 samples on each of M1/M2/M3 have peak horizontal wrist-from-shoulder distance 0.4703 → 0.1377 m and no brief air blend, with matched controller state, floor, input, velocities, heights and real 1.8 m/s land event. The slow comparison is 24 decoded images at 20 playback fps (3× slowed), 1.20 seconds, no audio or device/performance claim. MP4 SHA-256 `972093cc9002118ab5633fe2cb1fb24d19c54b7150f66fec8236bd885650adbe`, paired PNG `a69db3f9ecff28b939810d59a0de7a2c8f5bd01af082f29eae9b7d4090955d26`.
- Real ordinary-menu three-mission synthetic route: independently before/after launch, 105/105 each in window and headless; all three rewards/persistence identical. Actual Space on first actionable Pine floor tick still jumps for human (8/8) and mechanical (9/9), with identical simulated controller states, velocity, position, camera and jump/landing signals. The actual jump animation enters earlier rather than waiting for the old spawn crossfade; later landing still renders the intended blend. Actual Training deck walk-off (7/7 old/new) keeps identical gameplay and animation trace including the 7.65 m/s landing and ground blend. Only the human M3 visual is paired; native machines and devices not checked.

### M3 extraction → M4 Depot handoff, same game process (2026-11-27)

- Witness only; no runtime changes. All 261 runtime blobs and seven inherited test inputs were verified against `a1e9782d4130d1cd05a2ce67c8a351f1f4715d96`. Fresh isolated profile, real front menu and controls via synthetic inputs, no fake rewards or teleport. The continuous window starts at 67.08% M3 extraction, shows one paid survey report, returns to the real menu, selects Depot and enters the new grounded, controllable sortie-4 with objective “到西侧供电柜启动闸门” and the west cabinet target.
- Actual cloud Godot 4.6.3 X11/llvmpipe, at 1280×720. One uninterrupted clip, 61 captures at a 6-step stride from the fixed 60-step simulation, 34 unique PNGs, 6.1 s at 10 Hz, no audio; decoded fully. SHA-256 `fcfb80488030a466b04b76f9ece0fe7017801251d319da4577f6af82397c7514`. Not a performance measurement or native platform acceptance.
- The same process continued through actual Depot power, dispatch and extraction. Four distinct paid receipts preserved once each, Floodway unlocked without being completed. Headless 153/153; window 154/154; a fresh idle process re-read the same cloud visual profile 4/4 without changing bytes. The main SHA-256 `1305365d1bf14c63b011764f0436e0c4c6709304e51d98fc74ab820f4ef2b46c` and backup `cbf03343be00208379da9351044191ef62fd02d58c04a9be58f4c029ee3bf281` also match the headless run. The clip is only this handoff, not the complete campaign.

### M4 extraction → M5 Floodway handoff, same game process (2026-11-27)

- Witness only, no runtime changes. Verified 261 runtime blobs and 10 inherited test inputs against `d47f3031cd4ad97e25f29edde9df4312115283cf`. Fresh isolated profile, regular menu and engine synthetic input; no injected rewards, profile writes, teleports or flood-clock changes. The continuous window starts at 67.22% M4 extraction, shows one paid dispatch manifest, goes through the menu and enters grounded, controllable Floodway sortie-5. The objective is “沿西侧高桥或东侧低桥穿越泄洪渠”; the minimap highlights west, while the nearby shield's projected marker can partially clip at the edge at 720p. This is not an all-resolution UI acceptance.
- Actual cloud Godot 4.6.3 X11/llvmpipe, 1280×720, 45 uninterrupted sampled game frames (29 unique, fixed 60 simulation steps per second, six-step stride), 4.5 seconds at 10 Hz with no audio. Full decode verified. MP4 SHA-256 `c4f60e234acf5a533a53583ceca8436b98b77906174110afdaa86e7a470e1c0c`.
- The same process continued normally across the west high bridge during peak flow and extracted without awarding early. Five distinct rewards paid once each; Ridge unlocked, not completed. This focused witness stops after M5 even though it uses the main-six harness mode names. Headless 189/189, window 190/190, reopened cloud visual profile 5/5. Identical main `ee8de08b2d2dec1ffe737806a0e15abcf9164df3b1af88e2276c44196289b449` and backup `3d24679951455ae1d4298a1c6641199940fff34ef535e5d50e2fc1a8d97f6c35` bytes across both runs and after reopening. This is not the whole campaign, native device validation or release packaging.

### Floodway spawn shield billboard clipping (2026-11-27)

- Removed only the nested shield Label3D in Floodway; it was the duplicate training-style billboard and clipped the left edge on the default camera. The physical item, original HUD locator and normal single-E prompt, interactions, camera, shared styles and Training assets/labels were not changed. Other nearby 3D weapon labels are untouched; this is not all-label UI acceptance.
- Cloud Godot 4.6.3 X11/llvmpipe at 1280×720 and 1280×800, from copies of the legitimately earned four-clear profile. The candidate spawn output exactly matched hiding only the original nested shield billboard in both sizes. Matched normal walking behind the shield, standing still, actual E prompt and one tap yielded exactly one pickup; after the pickup the baseline and candidate images are byte-identical at the pixel level at both sizes. Candidate kept the HUD locator at spawn. Four headless and four rendered runs were 16/16 each. The original wet east denial, reverse west denial, valid west crossing and same-sortie settlement regressed at 75/75 each with identical main/backup save bytes. This is no native-device acceptance.
- Paired visual sheet SHA-256 `3866ee5dee2661285116c6ad2b0293dc5744bf460d3e49d1f47a833c0ac0f252`.

### Compact menus and direct chapter transitions
- User-approved compact front menu, pause/options and settlement: align related controls, shorten labels and remove redundant recap text. Preserve real artwork, keyboard/controller focus, recovery/status, functional glass controls and no dark decorative top strips, inventory or gameplay HUD redesign. The two smaller menu previews were actually rendered at 1280×720 and ×800; layout bounds also checked at 1920×1080 and 2560×1440.
- On a durable first clear, Next continues directly; Return stays available. M6 optional operation is a separate explicit choice. New scene load is asynchronous, the entire view fades out/in, and the chase camera is placed before the incoming frame is revealed. No save schema, level rules, rewards, map geometry or character selection defaults changed.
- Blank-profile Linux headless run `qa_campaign_all_direct.gd`: actual pointer and Enter used for each of the five handoffs, including the two transfers within the same Pine scene; 162/162 and 5/5 fresh-process checks. No menu visit between missions; six unique paid receipts and one reward each; final save SHA-256 `0fc84d022b7ba1d80ec1c23f52b2479b62a5c05fcca71e740c58acda6f8dc0a2`. Induced next-mission save failure reveals existing recovery and preserves the previous receipt (33/33). Old menu recovery and optional loadout retain their independent input paths.
- Godot 4.6.3 Linux X11/llvmpipe, actual rendering with synthetic route input: M5 north extraction → settlement → Next → camera-ready Ridge and its first objective. H.264 preview has 38 samples, 3.8 seconds, at 1280×720 (not measured FPS or packaged gameplay). SHA-256 `74f59cb81b3a9f750f1f6a143bbf44459c3b936ef1ac4c0e444c7a93292d8fbc`; paired menu screenshot `82cf97e1ec572d18fb9b3bfc520ac5eeb45879eac65c61f9a3a46b4a8494d936`. Ridge still has a clipped left-edge world pickup label; it is not part of the menu. Native Windows/macOS performance and package acceptance remain open.

### Ridge screen-edge shield label
- Video review of the M5→M6 transition showed the cropped shield billboard at Ridge spawn. This patch removes only the nested 3D shield label in Ridge's shared gear setup, in both the main mission and optional signal operation. The shield, small HUD locator, actual E prompt, pickup and all world positions remain unchanged.
- Godot 4.6.3 Linux X11/llvmpipe: matched real spawn views at 1280×720 and 1280×800 after ordinary menu deployment from legitimately earned five- and six-clear profiles. In both missions the visual candidate is pixel-identical to the baseline with only the suspected shield label hidden, and the matched images after pickup remain pixel-identical. Actual WASD and one E add exactly one shield and leave the active profile unchanged. Independent headless paired input checks also passed. This is cloud renderer evidence, not a native release.

### Final main settlement to the explicit optional operation
- `tests/qa_ridge_side_transition.gd` starts with an earned five-clear profile, completes the actual two-wave M6 defense and north extraction through existing input, then clicks the real “开始支线” button. Waiting on the settlement does not auto-launch. The guarded fade goes into a fresh instance of the same Ridge scene with the jammer-only objective and map marker, default loadout, and actionable player. No front-menu visit, no carried defense wave, and no changes to the six paid receipts.
- Same-process play disables the live jammer, records the sample with ordinary held E, and extracts for one archive and exactly seven total receipts. Headless and Linux X11/llvmpipe each 99/99; fresh-process read 3/3. Both paths write SHA-256 `74bfc672966509ef717af58a48ddd0bfc897900aae7b1617cf3980036850bbf6`. Both resolved the existing Ridge shield patch in separate paired main and side regressions, 43/43 and 56/56 respectively, with identical original/candidate primary and backup save bytes.
- 37 consecutive 1280×720 software-rendered samples over 3.7 seconds, actual synthetic game inputs. Decoded footage shows main extraction, separate optional choice, title and steady chase camera with a live optional objective. SHA-256 `9fd982735c5af8a42e3041d20b798e09204014c6582df12a2c5aac188dfdce24`. This is a test/documentation-only change, not native acceptance, human pacing, or a packaged release.

### Scene-first mission lobby
- Kept the current campaign routing and profile authority. The startup screen now presents a full-bleed location image, a compact selection and appearance column, and a single high-contrast launch action next to the genuine chapter number and mission briefing. Map changes fade in 0.18 seconds. Functional controls remain translucent; no added top strip, external font, game HUD redesign, or borrowed graphics.
- Reference review: player hub screenshots at [WSGF](https://www.wsgf.org/dr/arc-raiders), the actual [ARC Raiders designer case study](https://www.hazberg.com/case-studies/arc-raiders/), [Housemarque's gameplay-first Returnal design](https://blog.playstation.com/2021/05/11/unpacking-returnals-ux-design-gameplay-first-ui-retro-futuristic-tech-and-accessibility/), [Kenney's CC0 Sci-Fi UI](https://kenney.nl/assets/ui-pack-sci-fi), and the [Godot Game Template](https://github.com/Maaack/Godot-Game-Template). Borrowed hierarchy and interaction ideas only. Two project-rendered field images for Depot and Floodway use fixed capture-only viewpoints with gameplay overlays hidden. Neither the scene art nor the selection UI pretends to be a live avatar display.
- Godot 4.6.3 Linux X11/llvmpipe, real menu: same selected action old/new comparison; actual rendered 1280×720, 1280×800, 1920×1080 and 2560×1440. Standard pointer changes through all unlocked chapters, correct background assignments, stable profile on navigation, keyboard Enter deploys selected optional mission. Headless and windowed 22/22 each. Isolated real menu recovery, optional loadout and gear issue validated separately. No native platform or released package claim.

### Shorter action text
- Removed the training blurb, repeated side-operation label, repeated success under completed campaign, and redundant saved text in regular settlement. Briefings use one concise objective while preserving constraints such as waiting for ebb at the east low bridge and the correct extraction point. Settlement keeps earned items, actual next actions, and explicit save/load failures; pause keeps the redeploy caution. No changes to saves, routes, rewards, or control layout.
- Windowed and headless menu 24/24 each (four real window resolutions and Enter deployment); completed-profile reload 22/22, real optional defeat keeps its outcome 25/25, recovery 17/17 and 21/21, optional equipment 32/32.

### Training downhill forefoot clearance
- On the same authored stair route, a pinned forefoot can still cut into a level tread when ankle and ball casts agree. Limit the correction to this grounded, steep sole posture with a lower level tread ahead. Roll only the existing ball-bone basis (and its leaf) about its unchanged center. The last valid axis and a rate limit ease that visual correction out; no ankle target, hip, collision, camera, stance or progression changes.
- Actual default-human skin, 196 fixed steps. Left descent exposed-boundary depth at sample 142: 30.33→23.32 mm; maximum on the whole descent: 30.33→27.72 mm, with 568→528 vertex/samples deeper than 10 mm. A different shallow sample increases by up to 0.43 mm (no extra sample over 10 mm); not a full penetration fix. Right foot and uphill unchanged. No measured ankle, pin or other-bone displacement aside from the toe leaf. Relative correction step ≤8.50° at 60 fixed steps.
- Godot 4.6.3 cloud X11/llvmpipe, real 1280×800 gameplay with synthetic commands; only two of 66 sampled views changed, confined to the local toe pixels and nearby shadow. Headless paired checks: steps 8/8, push hand 8/8 and armed traversal 340/340 on both. The 1.9-second attachment is a half-speed fixed crop of the original adjacent images, SHA-256 `fc16fb1db176cb2ea541306a67061ae62705fd3613488eb88c148c71f471995b`. This is a narrow presentation improvement, not hardware, native performance, release, or pending rifle-stow acceptance.

### Desktop pack reference-art exclusion gate
- `tests/check_desktop_pack.gd` checks a mounted export from an empty working directory. It loads ten representative runtime resources (front menu, four map scenes, two lobby backgrounds, rifle audio and two fonts), checks that the seven retired Wenrexa preview files have neither an active remap nor a leftover texture cache payload, and rejects populated development-only trees. It does not certify all assets or replace a platform launch.
- From 269 Git-blob-verified project/runtime files at `2fddab5c73e2223b29eea022af51ee31c5c824a9`, Godot 4.6.3 Linux generated both Windows x64 and macOS Universal **PCKs**, not executables or archives. Each is 66,410,952 bytes, SHA-256 `b497d3486fd1c3942b3248faec16c1dc8b36adae3da28bb2636917da926faa82`. Both passed the mounted gate and started the original menu under Linux headless without a source project. No platform-specific executable, signing, real gameplay video or native testing was performed. A fresh negative Windows-preset PCK with one exclusion removed was rejected specifically for the old atlas (exit 1).
- Before releasing, run this gate on the actual exported PCKs, check the accompanying attribution/notice files in each exact distribution ZIP, and test installation, normal play and settlement on authorized Windows/macOS environments. Forest provenance is recorded in `docs/validation/pine-integration/CURRENT.md` and `SOURCE_RECEIPT.json`; the rifle sound provenance is in `assets/licenses/rifle-gun-shot-02-PROVENANCE.md`. Verify those notices are represented in the new archives rather than relying on the old v0.0 workflow's `*.txt` copy. Pack exclusion does not clear rights to historical previews in the source repository. No package or release was uploaded.

### Campaign quick start and archive notices
- Replaced the development README's obsolete silent sword-demo instructions with the current campaign entry, actual character choices, first-clear “下一关”, and explicit optional “开始支线”. The older sword report remains linked separately. Neither the v0.0 tag nor its release description changed.
- Added the recorded Poly Haven Pine Forest credit and archive receipt, plus the LilMati rifle-audio provenance, to the desktop notice set. `tools/campaign/desktop_notices.py stage NEW_DIR --project CHECKOUT --godot-notices ENGINE_NOTICES` stages only notices from the exact build checkout and pinned Godot 4.6.3 files. It does not overwrite an existing directory. `verify FINAL.zip` with the same options requires the exact notices once at the ZIP root or under `licenses/`, as staged. This does not upload, export, install, verify a signature, or certify the legal scope of unrelated assets.
- Cloud verified staging and read-back of all 20 real notice files in a notice-only fixture ZIP. A missing audio provenance entry, changed provenance bytes, duplicate entry, existing destination, and unpinned engine notice each failed as intended. No executable, production archive, platform launch or gameplay change. Next actual distribution must also run the PCK gate on the archive's bundled pack and satisfy separate native acceptance.

### M5 east bridge: finish during rising water
- Exact tested development source `25f2de44c63f2499d4b7e9a1016a95fd1ed40312`, 273 matching runtime and harness Git blobs. The regenerated editor cache kept the same icon texture source/destination/options and assigned it a different import UID. There are no gameplay or UI changes in this evidence checkpoint.
- `tests/test_floodway_amber_capture.gd` uses the existing actionable campaign menu and ordinary synthetic WASD on an isolated profile with four earned clears. It observes the production clock, enters the east bridge during dry, records the actual crossing while rising (before high flow), sees only the north extraction waypoint, and requires the normal three-second exit dwell. Exactly one new floodway report, five total receipts. A separate process reads the same rewards. No clock, position, or save-objective injection.
- Godot 4.6.3 Linux X11 / OpenGL Compatibility Mesa llvmpipe, 1280×800, 44 window checks, 38 headless checks, 3 cold reopen checks, all pass. One unsupported V-Sync setting warning; this is not a hardware, audio, or packaged run. Continuous silent 10.2 s from bridge approach through settlement: 102 sequential samples at 10 Hz (96 unique PNGs), MP4 6,547,418 B SHA-256 `a2e70934d4fab440b931c66eb6461394df45eff7a244584e778cfb5bb23274b2`. Viewed decoded approach, rising water, exit and settlement. It complements the earlier high-flow denial and does not cover the full M5 sortie or campaign.

### M5 rising-water warning priority
- At `a280336d1a86ba2a1380839c448527cdf665041a`, normal E equipped the south-bank chest armor with 0.467 s of dry left. The live rising phase began with 2.35 s still on the equipment toast, longer than the full two-second warning. Before: the left HUD row showed the equipment confirmation rather than “东桥水位上涨，不要进入”. After: Floodway marks the existing detail as priority only during rising water before crossing. The shared HUD uses the same row and restores the normal toast rule outside that condition. No new copy, panel, layout, route or equipment changes.
- Same camera and identical starting profile in 1280×800 Godot 4.6.3 Linux X11/llvmpipe. Dry and high-flow frames pixel-identical; rising changed only x=40..171, y=93..105 (HUD row). Two windows 26/26 each, baseline and final candidate headless 19/19; existing east/west/high-flow rejection 42/36/38. No native device, audio or package verification. Scope: reproduced ordinary pickup and rising warning on south bank; the already-on-bridge copy is unchanged.

### Full M1 capture gate: route passes, dense cloud footage still incomplete
- Reconstructed the runtime/normal route from 270 exact Git blobs at `6bd77cbdcbe49379161a81c1b966d24a726a709e` with Godot 4.6.3. `tests/test_m1_continuous_viewport.gd` is an opt-in capture harness, not gameplay or an engine setting change. It uses the live menu, default player, ordinary synthetic input, actual pickup, opens the backpack and clicks the picked item, powers the console, dwells at extraction, and returns through settlement. Run with `--fixed-fps 30` and a fresh isolated profile. Use `--headless-check` only for logic; a renderer uses `--frame-dir=/absolute/new/path` after `--`, and the capture writes `route.json` inside that directory. The renderer draws 1280×720 every third process frame, up to 600 JPEG samples; don't encode a full-take deliverable unless the test exits zero with all milestones and complete samples. `tests/test_m1_capture_readback.gd` checks the same successful profile in a fresh process.
- Headless route: 34 checks, 13 milestones, 1,294 fixed process frames; a separate process confirmed one unchanged receipt, same save hash, and M2 unlocked (4/4). A 30-step clock is not human gameplay pacing.
- Real Linux X11 / OpenGL Compatibility llvmpipe viewport samples reached the forest with no route failures yet. Name these incomplete runs: default capture stopped at 94 JPEGs (19 forest intervals, median 8.94 s per sample); test-only MSAA off and 3D scale 0.55 stopped at 96 JPEGs (22 intervals, median 3.91 s per sample). Both were stopped as bounded measurements before the first pickup, not failed gameplay. The baseline runner was stopped by TERM and printed a shell parse error when resuming the launcher after it had been edited for the separate trial; no recorded baseline exit file. The preview exited 143. File-time intervals include draw, read-back and JPEG write; not GPU or game FPS. No complete visual take, video, native device test, release, or runtime graphics change.
- Do not repeat the current software forest profile for a full capture. With a different authorized renderer, first confirm a bounded forest sample can sustain the needed budget, then run the complete route and independently verify the exact final app and save. Short supplementary visual QA is distinct from the continuous campaign acceptance.

### M1 capture integrity and bounded presentation comparison
- Capture now reserves a new leaf directory atomically (the parent must exist), so a retry cannot overwrite a prefix and preserve an older tail. A rendered take keeps its schema 2 `route.json` with the JPEGs. After capture exits zero, run `python tools/campaign/verify_m1_capture.py "$take"` and use its returned count with FFmpeg `-xerror -frames:v "$count"`. Verify the decoded count against the receipt before delivery. Headless or failed/missing receipts, missing or extra frames, unordered/missing milestones and mismatched cadence are rejected. The fresh directory and exact numbering protect ordinary retries, not deliberate post-capture tampering. The guard and verifier are test tools only.
- Godot 4.6.3: 8/8 directory cases (the old sample remained unchanged), 34 headless route checks / 13 marks and 4/4 in a fresh process. The verifier rejected 11 deliberately invalid cases and allowed a 395-sample synthetic JPEG fixture, whose encoded count and size matched. These fixtures are not actual continuous forest footage.
- One bounded normal menu deployment reached the M1 forest in a fresh cloud profile. X11 / OpenGL Compatibility llvmpipe, original 1280×720 visual settings, same paused first forest camera. Six interleaved draws alternated presentation on/off; all six viewport pixel hashes match. Excluding the cold first draw (22.48 s), the combined draw + readback medians were 7.23 s with presentation and 7.11 s without (two and three samples). Warm draws took 6.83–11.93 s; readback 4–13 ms and JPEG writes 23–57 ms. This does not establish a useful speedup, so normal presentation remains unchanged. It is not gameplay FPS, a complete mission video, target hardware or native build acceptance. Do not repeat merely by changing JPEG or window presentation; use a genuinely different authorized renderer/strategy or cover a different high-value game segment.

### M1 close-range recon: genuine diagnostic, not camera acceptance
- Reproduced from 270 matching tracked source blobs at `9ff9a9923299ca92645a29574fdebf253c327195`, Godot 4.6.3 Linux. Manual route `tests/test_m1_recon_short_capture.gd` extends the existing normal `verify_recon` route. Fresh profile, original scene/camera, actual menu/keyboard/fire input events with the existing scripted-look seam. No gameplay, visual, save or input changes. Headless route exited 0 with 28 checks.
- X11 / OpenGL Compatibility llvmpipe, original 1280×720. From the first detected player damage, 36 contiguous unique viewport samples at 5 Hz (7.2 s), including two registered hits and four final frames after the guard is defeated. Exact trace checks: original player health 1350→1255; both real hit records accepted; captured start/end states 3→6. The viewport run exited **1**, with 28 functional checks passed and one failed recording-only check: the 36-sample budget ran out during the ending linger. The clip is therefore a bounded diagnostic, not a passed take or the whole encounter/mission. No audio.
- Decoded representative frames show the camera pitching down at close range and the third-person character fully leaving frame near the hit; the blockout guard is easy to mistake for a prop. Because look uses a scripted seam, this does not establish normal mouse behavior or the cause. Preserve the original production camera; only follow up with normal input and a defined repeatable visual failure. Diagnostic MP4 SHA-256 `b11de521ca5e917c3243440ad57070f30104063f5d482cf8744dd3dfcceb7216` (36 decoded frames; source receipt SHA-256 `898a14daab0bb8cf7feaa5b45efec32762c38bb28c7d5d4b00f6b37ae8504e1d`). Do not run the identical take just to extend the linger. No package or native acceptance.

### M1 recon silhouette candidate held for defeat grounding
- Tested a reuse of the original ARC mechanical shell, rig and CC0 idle/walk; added a local slate finish and retained the existing face cue. This is a candidate, not runtime art. No third-party model, asset replacement, player/camera adjustment, new physics object, or change to damage/perception/warning timing. Candidate source blob `dc2b07d69b81a69ee9861da1a6e6d3839b16abc9`.
- Paired real Godot 4.6.3 Linux X11 / OpenGL Compatibility llvmpipe stills at 1280×720 in the normal M1 world, using an identical diagnostic camera, not a player-camera pass or a motion recording. Four matched states (two patrol samples, actual warning and defeated): exact anchor, orientation, state, velocity and cue records; same original capsule, 30/30 each headless and 35/35 in each window. Decoded same-camera images show the human-shaped scout and visible warm warning. Initial QA-still attempt used a transient camera matrix and pointed at the ground (not evidence); corrected QA camera applies its initial transform before activation and disables interpolation for that camera only.
- **Do not merge yet.** Mesh vertex probe against actual terrain at the matched defeat measured about **17.4 cm** ground clearance for the candidate versus **2.0 cm** on the block model, despite unchanged collision and fall logic. Retune the cosmetic final pose/ground contact independently of hitboxes and particle effects, check more than one presentation pose and a short paired rendered sequence. Keep the original art until visual regressions are absent. Same-camera contact sheet SHA-256 `4f2178293dd4137df31afe95478389c7ed0a63a50bc41225aba8b3323dd999bd`. No gameplay/visual acceptance for the normal captured-mouse camera and no package.

### M1 recon art integrated after the grounding corrective gate
- Pine alone opts in using its existing terrain-only sampler. Original mechanical shell and CC0 idle/walk, slate finish and original warning cue. At defeat scan the posed shell once, sample terrain under its X/Z support cells, and adjust only the visual child's Y within bounds. No per-frame ground work, no ragdoll or extra collider, and no change to controller, camera, damage, warning duration, targeting, perception, saves or Ridge art.
- Exact source on Godot 4.6.3: inherited Ridge STANDARD/SCOUT/GUARD all still use existing meshes; real Ridge M6 from the prior five legitimately earned receipts, normal synthetic input, 43/43 including defense, dwell, one reward and return. Pine 30 headless, 36 stress checks. In the actual encounter, 17.4 cm held candidate clearance became 1.8 cm. Three flat and three nearby roughly 24° test poses with varying heading and animation phase, sampled by a denser independent grid, ended at 0.8–1.8 cm; actor root unchanged. One-time 7.3–8.7 ms in these cloud headless fixture samples, not target-hardware data or observed frame rate. This is contact at the lowest support point, not all limb contacts or continuous pose/steep-edge coverage.
- Actual M1 Linux X11 / Compatibility llvmpipe synthetic-input diagnostic, 32/32. Two real 1280×720 frames from the same frozen defeated state and diagnostic camera: the left restores only the held candidate height; the right restores the actual production correction, without moving the physical actor. The first comparison was invalid because same-frame interpolation returned identical pixels; fixed in the QA harness only. Final pair shows the difference, compared and read back. Contact sheet SHA-256 `e0b05e8cae9b63e8fc527c6f23ecaaf941ab2501ea746aea8d15e7c6386954bb`. This is a still comparison, not continuous encounter or human-input camera acceptance. No package or native verification.

### Pine close-range camera: normal event path, no disappearance in this sample
- Rebuilt 270 exact tracked sources at `83b8d7cb66b7c764523c5e88b2e723fd84528946`, Godot 4.6.3 Linux X11 OpenGL Compatibility / llvmpipe 1280×720. From actual menu deploy, reached the normal M1 recon encounter after opening the objectives. Actual synthetic `InputEventMouseMotion` through the captured production camera handler, plus right mouse focus/release; no `add_look`, target-steering script, firing, different camera or physical device. The test records 11 original viewport stills and the matching world/camera telemetry. 60/60 checks, exit 0.
- At a guard separation of 0.715–0.810 m, approximately 43.5° horizontal sweep, pitch sample range −3.14° to +4.50°, boom 0.765–2.274 m. Three samples show ordinary geometry shortening the boom, but it stays above the 0.35 m hide threshold. Character is visible and head projects into frame in all 11 recorded samples. We did not reproduce the full model disappearance from the earlier scripted-aim footage in this specific mouse-input path; don't claim all aim angles or motion between these samples are covered. Do not patch the production camera on this evidence.
- Four reviewed frames are in the diagnostic sheet (SHA-256 `751a6983c593df768ee3004476ddfc7cfaa996720b16fa39b399d569e9221d40`; source telemetry SHA-256 `de85c29661650f4ab4c856c61bc1e462ff1b1ac5435e49ed0e102acd81521431`). These are sampled stills, not a motion video, subjective human-input, hardware performance or release acceptance. No detached impact comparison was made; no firing or balance touched. Do not repeat the same stationary sample for a cosmetic count.

### Pine close-range camera: steep down-look visual follow-up
- On exact 271 tracked source/test blobs at `98b7d25a59010fc8cb4901e826ec5e47e63d394d`, Godot 4.6.3 Linux X11 Compatibility / llvmpipe, original 1280×720. Fresh profile, real M1 deployment and live recon; synthetic relative events go through the normal captured-mouse handler and normal RMB. No scripted camera seam, physical device or firing in the visual probe. Seven genuine viewport samples, 23 intervening input-tick telemetry rows, 51 checks passed, exit 0.
- At 0.715–0.810 m from the guard, looked down to −66°, including −51°, −59° and −66° with RMB held. Recorded model stayed visible, head in front of camera, and boom 0.528–2.333 m; nine measured rows had normal obstruction. This did not reproduce the earlier disappearance for this stationary route and limited 8.2° yaw change. The initial image still shows a clipped-by-frame shoulder during close normal framing, not full character disappearance. Not a continuous take, all frames, physical mouse, aim/shot combination, or a fix.
- Independent headless re-run of the earlier scripted-look routine on current runtime: 28 checks passed with 25 hidden-model rows out of 90; at about 0.81 m from guard, seven hidden rows occurred around −51° to −66°, yet similar pitch was visible later. A second cluster occurred at 1.40–2.29 m. Pitch and guard distance alone are not sufficient to reproduce; do not change production from this diagnostic. If this resurfaces, isolate the matched yaw/position during live movement rather than repeating the same stationary takes. Preserve collision-safe close framing.
- Visual sample sheet SHA-256 `cd1796c66c017ff52ffebaf2dbc4b1906c9e996ea2599416f544baa2800ced68`; telemetry `8191b060575f21cc96f39155e823e50283ed135c654406769faeccb293e06429`. No production, release or acceptance change.

### M4 Depot: continuous Backpack interruption through actual gate lift
- Exact `e2c79f5ba02e4f94470229e7589b61a041cbe244`, 272 tracked runtime and route blobs, isolated copy of the normal first-three-clear profile (SHA-256 `f928536ba3972c8637b6a50c5f0abcdb0fb07b186ae573af7abf6fbb732478a8`). Normal menu to M4 and WASD to power cabinet; synthetic input through normal E/Tab/captured-mouse handlers, no teleport or direct objective mutation.
- Uncut 5.72 s cloud Linux/Godot 4.6.3 X11 OpenGL Compatibility llvmpipe 1280×800 viewport sequence, 49 samples (44 pixel-distinct), fixed 60 process steps/s, one sample every seven steps. Twenty-one window checks, 20 separate headless checks. Opening Backpack at 46.7% clears the partial hold. Close with E still down: no recorded objective, no reward, no gate motion. Release and hold again: one power event, gate physically rises at least 3.2 m, objective moves on; no premature Depot reward. This is the console segment only, not a full sortie, native input, audible recording, or package verification.
- Read back the complete encoded video and reviewed partial, overlay, return, and opened gate frames. MP4 SHA-256 `44e9445a8850b6ff11c06254a18990b512466024e82e09d6284d82757f3d0d63`, capture receipt `1428e8df968d95d9a3edb45208e97db72d3cd34c62921b4e69684621b223a41a`. Test-only baseline; no UI, layout, camera, gameplay, save, or package changes.

### M4 Depot: accept a new interaction immediately after Backpack closes
- Baseline `72796d1afe17d17ad5e7696cbd10fab37c324e9e`: start a valid hold, open Backpack, release inside, close neutral, and send a new interaction before the first resumed physics callback. The old remembered pressed bit swallowed the new keyboard E and controller X edges despite the latch being clear; with a neutral tick first, the baseline continued normally. Cancel now samples both the release latch and previous pressed level from the same actual input level. Depot only; old held-through-close or first pressed inside still requires release.
- Cloud Godot 4.6.3 headless, normal M4 route from an isolated actual three-clear archive: 8 input-order cases (synthetic Tab/E and View/X across four timings), 19 checks each, gate opens only after one valid hold without premature pay. Full M4 baseline/candidate 35 each; final primary and backup saves byte-identical, one dispatch reward.
- Exact 272 runtime and route files on cloud Linux X11 OpenGL Compatibility llvmpipe, 1280×800, matched camera and synthetic keyboard order. Verified press and close happened in the same physics frame count. Baseline reproduced zero progress (exit 1); candidate had 36.7% after 22 ticks, raised the real gate after the hold, 19 checks passed. Same-stage actual image comparison SHA-256 `77e72b3ac15e31ab0aeb8543d95d4b794a770b7307ed18d31dae7b47b10565c8`. Not a recorded continuous video, physical peripheral, hardware or package test. No UI, copy, map geometry, reward or save change.


### Optional Ridge: accept a fresh scanner press immediately after Backpack closes
- Baseline `523c695a3e9b8ae5b6499d9ec7b40387f8db6181`: on the normal optional contract, disable the live jammer, return to the physical scanner, interrupt a valid partial scan with Backpack, release inside, close neutral and re-press before the first resumed physics step. The remembered pressed bit swallowed both new keyboard E and synthetic controller X; one neutral physics step first worked. Only Ridge cancellation now synchronizes the previous pressed bit with the sampled release latch. A press held through closing or started while Backpack is open still requires release.
- Cloud Godot 4.6.3 headless: baseline fast keyboard/controller cases each reproduced the one failure in 64 checks. Candidate keyboard fast, keyboard with a neutral step, held-through, held-inside and synthetic controller fast: 64 checks apiece. The interruption doesn't settle or pay. Completing the physical scan and extraction dwell pays exactly one side archive, preserves the six main receipts, and leaves the primary and backup archive bytes identical in the matched completed runs.
- Exact 276 tracked inputs; changed runtime blob `15e106421f495fb19a67fb9cbd367a9fe38db818`. Actual cloud Linux X11 Compatibility/llvmpipe, 1280×720, matched scanner frames after 22 fixed steps: baseline 0%, candidate 21.57%; candidate 66/66, baseline only the expected lost press failed. E and Tab were synthetic; the fixture uses the existing camera seam for the jammer. Same-stage screenshots with an enlarged hint, SHA-256 `0875ab0813cd5b07664e955441f42f486110958363fe1e829ab5ccf72e3efb56`. No UI, timing, geometry, reward, package or physical/native device change; not a continuous recording or listening audit.


### M5 Floodway: fresh armor pickup after closing Backpack
- Pinned baseline `28127d84adf59a90bb39486bb00f5ebcb6aeab56`: held Interact outside gear reach, moved normally into actual chest armor range, opened Backpack, released inside, closed neutral, and pressed again before the first resumed physics step. Baseline swallowed both fresh synthetic E/Tab and X/View sequences. A neutral physics step beforehand worked. The Floodway-local change samples the previous pressed bit alongside the release latch in cancellation; it doesn't touch the crossing or extraction rules. Old held-through or first-pressed-inside inputs still do not equip.
- Exact 274 tracked inputs, Godot 4.6.3; headless baseline fast pairs each 48/49 (the expected missed tap), neutral 49/49. Candidate five timing/device cases 49/49 each. One ordinary armor equip, no early report, normal west bridge crossing and extraction. All completed primary and backup saves byte-identical across both builds, one Floodway report and the four prior receipts preserved.
- Actual cloud X11/llvmpipe 1280×720, matched same-stage screenshots after seven fixed steps, synthetic keyboard. Baseline had no equip signal and no armor present; candidate equipped `armor_0` once, with armor visible on the player (51/51; baseline 50/51). Compared screenshots SHA-256 `513a28b1b9a76c425d0f9d9398221799b036dfb8c4966eacc2bcf149c602e540`. Only this gameplay interaction, not a continuous video, physical controller, native packaging, UI restyle or copy change.


### M6 Ridge: normal rifle pickup, Backpack equip and movement, one take
- Pinned runtime `9ff0d2536d05a8cd85b0d58b19156b701baa4c33` (275 tracked inputs exact). Actual menu deploy on an isolated legitimately five-cleared profile. Normal movement to the ground rifle, E picks it up once without equipping, Tab shows its actual occupied weapon grid. Single-click selects without equipping; a synthetic double-click on that visible grid cell moves the same rifle to the main-hand slot and releases the inventory cells. Tab returns to the same ready camera (0.44 mm measured translation and 0° rotation after settling), then normal walking with the equipped rifle. No shot, ammo change, duplicate rifle, objective or settlement.
- Godot 4.6.3 cloud Linux X11 Compatibility/llvmpipe 1280×800; 25 window checks and 23 separate headless checks. 5.0 s uncut, 60 timely samples at 12 Hz from a 60-step stream (36 different source JPEGs; Backpack holds several stills), silent H.264 MP4 SHA-256 `ca203777c64945a2d0658a10c47346680572a0a4299454855fdc699273bd0e38`. Cold capture directory, exact sequential frames, seven stage markers, complete decode and decoded key-frame review. Clip starts beside the rifle, after menu deployment. Synthetic input and actual rendered/native-game UI, not full mission, grip/animation acceptance, physical controls, listening, target PC or package.
- Only optional test and evidence record; no runtime or UI copy change.


### M6 Ridge: two normal shots around the Q shoulder swap, with game stereo
- Pinned runtime `2f49e8e7d3763f6ed8a7354a42bc1bbbb75bd5aa`, 273 exact project/route inputs. From an isolated earned five-clear profile, normal menu deployment and rifle pickup/equip, then synthetic RMB/left-click/Q in the actual mission. The player remains grounded at the same position while the physical camera offset crosses from +0.700 m to −0.699 m. Accepted ADS shots consume one round per side (24→23→22). No hit or combat outcome is asserted; the earlier five receipts remain unchanged. No runtime, UI, camera logic or audio mix edits.
- Godot 4.6.3, actual cloud Linux X11 Compatibility/llvmpipe. 21/21 checks in the offline Movie Maker run and separately headless; both reported one resource still in use on fixture exit. Raw master: 1920×1080, 257 frames, 30 fps, 48 kHz stereo PCM. Delivered a contiguous 121-frame, 1280×720, 4.03 s MP4 with the in-game stereo, SHA-256 `2cdd1329c6dd4292b31c86c9ae3fed712ced1c09a7376f62170eb27dd26a7a48`. Full decoded stream and eight key frames reviewed. Not a full sortie, hardware, or native package check.
- Exactly two onsets in the raw Master match the unchanged sourced rifle WAV, +5.50 ms and +1.50 ms relative to observed ammo changes. First 80 ms L/R RMS in dBFS: right view −19.63/−20.62, left view −21.45/−19.68. Both channels present after MP4 decode, no raw full-scale sample. Subjective listening was unavailable; objective stereo timing and levels do not replace it. Reproduce with the fixture previously used for ordinary Ridge tests plus `--write-movie` at 30 fps, extract the untouched stereo PCM as `master.wav` next to `evidence.json`, and run the verifier with that directory (its sibling `base` is the exact project copy).


### M6 Ridge: natural defeat, repeat deployment, then an uncut successful finish
- Exact runtime `b9fca8c4d4d6033516d79d7f79a1639bf1c0f9e8` (273 verified inputs), isolated five-clear profile. Normal defeat by actual scouts (no save fault injection), return to main menu, and a new sortie in the same game process. Ordinary movement, pickup, equip and LMB with the existing camera-aim seam; five scout defeats (10 accepted hits). The relay completes only after 18 s, no reward before extraction. Actual north exit dwell pays one M6 report, preserves five prior rewards and unpaid sortie 6 separately from extracted sortie 7. Fresh-process checks 4/4 with unchanged saves; matched X11 and headless primary/backup hashes were identical.
- Godot 4.6.3 cloud Linux X11/llvmpipe, 1280×800. 63/63 window checks, separate 61/61 headless. The contiguous silent recording starts at the **last** actual scout of the second sortie, not at defeat or initial deployment, and ends on the original success panel. 171 sequential source frames at 10 Hz (159 distinct), 17.1 s, full H.264 decode and eight decoded key views checked. Markers: last scout at start, down at sample 11, defend complete before reward at 97, extract once at 158. MP4 SHA-256 `a8ee490a10bfcaaa30f80af7167b3ba93e981250b0b46c6712737150eb455afa`. Not a physical controller, native install, complete campaign recording, listening check, or human timing benchmark. No UI, gameplay, save handling or asset edits.
- Optional fixture and capture verification only. Use the same five-clear Ridge save copy and synthetic test inputs. Launch with `--fixed-fps 60`, a real 1280×800 viewport, and a previously nonexistent `--retry-capture` directory next to the evidence path; the verifier expects the runner's exit, evidence and frames under that run directory.


### Ridge optional: returning player's carried kit in the map-led lobby
- Exact `6f1181b64f4c28d7a38ae8185591a4739af93c18` runtime, 277 verified project and fixture inputs. Reused an unmodified earned profile with six main clears and one prior side extraction, one durable Morningstar Pulse, no active sortie. Actual carousel exposed the chooser only at the side operation. Both Basic and Carry fit their rendered controls and text, with no overlap with character/map controls, neighboring mission labels, Quit or Start, at 1280×720, 1280×800, 1920×1080 and 2560×1440. Actual synthetic Tab reached the chooser and Space changed it without launching or altering durable progress.
- Normal side start recorded Carry on disk and issued one stowed Pulse; at the former physical pickup point there was no duplicate prompt, and E could not add another. Normal Backpack entry, cell select, Equip and return confirmed one equipped item and ammo 5/15; prior stash and receipts unchanged. Separate Basic control started without the weapon, retained one pickup and preserved Basic across normal redeploy without paying an award.
- Godot 4.6.3 cloud Linux X11 Compatibility/llvmpipe 53/53, headless 43/43 and separate Basic 27/27. Eight current lobby images plus one 720p equipped state reviewed, montage SHA-256 `da94949649a9679f31335b59eb6e81db60bc3cf4ec8abe97db71b659892f92c5`. No layout defect observed; fixture and evidence only, no production UI/layout, copy, weapons, release or save changes. Still images and synthetic input, not a video or native acceptance. For the optional visual run use a fresh `--matrix-capture` directory, the normal `--evidence` argument and the genuine earned-profile copy.


### M1 Pine: normal mouse/movement reproduces brief camera collapse by a fir
- Exact runtime `fd671761cd9c56e849e1a49f65903bbcbd8917e1` (272 verified files), blank isolated profile, normal menu and M1 supplies/power, actual patrol hit. Used captured synthetic relative mouse events (not direct camera calls), ADS, one accepted shot, RMB off then A/D plus turn. Cloud Godot 4.6.3 Linux X11 llvmpipe, 1280×720, at 60 fixed steps. Both complete baseline runs delivered 31/31 setup/route observations, but the camera issue is **open**: 107 observed samples, 5 consecutive hidden-player samples at pitch −75°, min observed boom 0.00147 m. Peak boom step for the whole sequence 0.6062 m (earlier than the disappearance); the actor travels around 4 cm per step near the disappearance. Matching sample 61 frame identical in both runs. This is not a passed visibility check, human input or platform acceptance.
- Read-only replay on the second run checks the same shoulder and camera sphere sweep. Near the disappearance the matching safe length is 0.28668 m then 0.00147 m; a short overlap query beyond the unsafe point identifies layer-1 `SourceTrunkfir1781` shapes 2→1 from samples 59–64. Guard distance is about 0.77 m, but it is not the returned blocker. The late-orbit prediction gate is not the trigger in this reproduction (focus blend is still >0.01). This is a collision-driven close-view fallback, not a diagnosis of every camera shake or an invitation to remove tree collisions. Nothing in runtime changed.
- Reviewed actual images; sample 61 shows the opponent and ground but not the player. Four-frame comparison SHA-256 `3d10a0bacac2475b512553b1b17f12e78004c19cc38aacef7817fc26eb50afb6`; read-only trace SHA-256 `b2a4a74961194d261f455ef7fbf8d06cbc54d1424befd2c03c0fc38601562c2e`. Reproduce with project default appearance and fresh XDG paths, real Godot X11 at 1280×720 and fixed 60, fixture arguments `--mode=verify_recon --stills=<new output directory> --evidence=<file>`. Keep the original collision masks and prove geometry safety before promoting a camera candidate.


### Pine: preserve the shoulder view around a fir and clear only the nearby needles
- Parent `d000b2e9d3614dc0133761a1ab4bb18760b4b902`; 273 exact runtime and M1 fixture inputs. Earlier camera-only tucked view kept the model active but the actual torso still disappeared behind needles. The final field view opts in only in Pine. After releasing aim while travelling and looking steeply down, bounded ahead probes use the measured interpolated pivot and original collision sphere/mask. On predicted obstruction, shorten the boom and tuck on the same shoulder, accepting only a continuously swept safe point. Existing collision fallback, Q and active aim are retained. Visual clearance affects only six near-fir cutout needle surfaces in a short lens-to-torso corridor. Retains trunks, dead branches, far LOD, terrain, original collision and UI. The optical effect fades back after the condition clears.
- Godot 4.6.3 cloud Linux X11/llvmpipe 1280×720, real M1 route and synthetic relative mouse/keyboard. Final Pine-only wiring 32/32, real single shot and movement unchanged. Original 5 hidden model samples → 0 in 107 observations, key boom .00147 m → .98 m, zero final overlap probes, release max world step .304 m, earlier unrelated ADS excursion unchanged. Twelve consecutive actual frames surround the old incident; the paired images show visible torso and opponent with trunks and remaining branches still present. Camera-only and combined per-sample camera, body, aim, input and health traces match. Inactive comparison sample 0 has mean .088 decoded JPEG levels difference, not pixel-exact. Delivered image SHA-256 `7e80732912a7af593d1a856e86baf46ddd72661bf8db969da76d4b5b792bafa1`, trace `c8cc94ce0941e3f5d71d616af16051bf39df4801b4dc5ac7e3a28b26e1ad78df`.
- Separate original/final headless controls: authored low-roof route 63/63 each, 97 overlap probes (zero overlaps); Ridge Q plus one shot each shoulder 21/21 each. No shipped build, native hardware or performance or physical controls sign-off. Optional normal M1 cloud visual check uses `--require-clearance` to require no hidden frames or overlapping lens and confirm that needles return to clear inactive state. The runtime does not depend on any QA flag. This addresses the reproduced incident, not all viewport occlusion.

### 背包护甲说明精简
- 基线 `5773d111faee0270bc6eaf71ea0ca0b93d7e3a3f`。护甲详情去掉重复的部位、操作和解释；未装备只提示拾取即穿戴及跌落保护，不再误写“按住 E”。已装备保留状态、耐久、本件及全套跌落减伤；已损坏时本件显示 0%。不改布局、玻璃、护甲数值或拾取键。
- Godot 4.6.3 云 Linux X11 Compatibility/llvmpipe，1280×720、1280×800，正常菜单空档进 M1，实际选中空胸甲槽，WASD 到胸甲后一次合成 E 按下获得 180/180，再开背包查看并回到同一行动。改前/改后各 19 项，四个独立 headless 复验各 17 项；主备档字节一致。两分辨率、两状态匹配画面，差异只在右下详情文字。对照图 SHA-256 `3bf88e9a07474ffaa08e6776957527b0354732996458b00391b231731e421ee7`。不计为原生输入、完整战役或发布验收。

### 仓库→泄洪渠：直接「下一关」云端实画
- 精确运行基线 `26954b6e7827724b168bf5ee48c8a96b2d6dbdf0`，270 个实际运行 Git blobs、7 个原测试依赖。隔离复用经过正常输入结算的前三关档案，不注入奖励、传送、改时钟或调用关卡加载 API。由正常菜单继续仓库，依次实际开门、调度、撤离。成功面板保留两项选择，点击「下一关」触发同进程淡出/淡入，不经主菜单；泄洪渠相机先就位，真实 HUD 显示两桥路线，恢复地面 WASD，四份前序结算原样保留且无提前支付。
- Godot 4.6.3 Linux X11/llvmpipe 1280×720，合成输入，42/42 实画，41/41 无窗；主/备存档字节相同。连续 31 样本（20 张不同，固定模拟 60 步/秒、每 6 步实画采样），3.1 秒 10 Hz 无声 MP4 SHA-256 `0f239000c7689239b0f0d8dd27254ba24d915b6310b2025992201aa556ab2115`，样本/事件记录 SHA-256 `9dda7c80fcc0bf8788233d7647be452d1340901ad08f3ca6ad3b2a0fe0d55dd3`，整段解码及关键帧已核。只对应 M4 撤离末尾至 M5 开场，不含 M5 结算、整战役、原生输入或发行验收。仅新增可选夹具，运行/UI/发布不变。

### 实勘→仓库：直接「下一关」云端实画
- 精确开发基线 `9b8eb5014a8e2b81e9990ebcfc224ac6d6091823`，270 个运行 Git blobs、7 个原夹具依赖。从合成正常输入挣得的两关存档副本启动第三关，无注入、传送或直接加载下一关。南北两站实际完成、北口撤离，仅一份实勘报告，两份旧回执不变。点击「下一关」淡出/淡入，不经主菜单；新场首次可见时跟随相机已就绪，显示西侧供电柜目标，默认人类落地后按 W 实际行走，未发第四关奖励。
- Godot 4.6.3 云 Linux X11/llvmpipe 1280×720、合成输入：窗口 42/42、独立无窗 41/41，主备存档分别逐字节相同；连续 36 样本（18 个不同）每 6 固定步采一帧，3.6 秒 10 Hz 无声 MP4，SHA-256 `30a2e9d0d9703295c5312529eb6b139031b8ba69ff90105493852ef4422ec285`，记录 `766ed16333b0fdeb8ffa5f894f57b7ad1cc3a204181beee1b6cdc15e49b80c30`，全解码和关键画面核对。首个采集在进入仓库后被原外部时限截断，未计入；最终只收窄录像起点和面板等待、给足云渲染时限，没有改生产。不是仓库结算、完整战役、实体输入或原生发行验收。

### 中继→实勘：同一地图直连，不返菜单
- 精确开发基线 `21ca3f33b663e168344aaa0e6d71fccbcb4d7b39`，276 项 Git blob 核对（271 项资源/运行路径和五个继承夹具）。从正常第一关结算的隔离副本，以正常菜单和合成鼠标键盘启动第二关，实际启动中继、取得记录、返回营地撤离，仅结算一份中继记录。真实「下一关」淡出/淡入；地图资源路径相同，但确认旧关卡节点释放、新节点就位，镜头带正确新目标，落地后正常 WASD。始终不返菜单，已付两项不变，无第三关预先授奖。
- Godot 4.6.3 云 Linux X11/llvmpipe 1280×720，窗口 37/37、原及仅记录标签校正后的独立 headless 各 36/36，三次主备各逐字节一致。连续 20 样本（12 不同，固定 60 步、每 10 步取一帧），3.33 秒 6 Hz 无声实录，MP4 SHA-256 `b59e149812d115a8c97d1bc3dbe52ded166f7c2ff37c84a2b0c514083d0ee3fc`，原始记录 `2e2eb07ab17a6560eacd052bdbeed68cff2fb3aecf39ab7610b26f9e1956f258`。已全解码并看关键帧。只新增可选验收和记录，不改游戏代码、UI 或包；不代替整战役、实体输入或目标平台验收。

### 首次回收→中继：空档直接「下一关」实画
- 精确开发基线 `ffaab7d1b31c4a4afd3a400601b1a59f096e9877`，276 项原 Git blob 核对。真实入口确认没有存档或备份，由游戏启动新手回收行动，用合成鼠标键盘实取两份物资、动力电池、启动供电并驻留撤离。只结算一份回收物资；面板「下一关」同进程淡出/淡入到松林中继，不返回主菜单。旧节点释放，第二关首次可见时相机已就位，目标是启动北侧中继；默认角色落地后正常移动，不提前授奖。
- Godot 4.6.3 云 Linux X11/llvmpipe 1280×720，实画 31/31、独立 headless 30/30，首关空档两次主备逐字节相同。复用夹具两种模式，既有 M2→M3 回归 headless 36/36 且主备字节匹配旧夹具。20 个连续采样（12 个不同），3.33 秒 6 Hz 无声 MP4 SHA-256 `8d1cc0d9ea7949d0a5b72342fa50a14d14d7575b6ce92f804b0d3e67cfb68be7`，原始记录 `ac66e1dca2a4ccb2b69656cd5c5f345b2262232180d0f69f32d4b88e0aed3049`，全解码且看关键画面。仅新增夹具模式与证据，不改运行代码、UI 或发行包；不代替整战役或平台验收。

### 六关首通：同进程录像预检
- 精确基线 `c42a61a99f66d6f455dd319a1af049dcffb57faf`，校验 271 个运行与资源 Git blob 和 12 个继承测试脚本。从空档的正式入口沿原合成输入路线通关，五次「下一关」直连，只有开始和第六关结算后主动返回才到主菜单。六个结算均一次，窗口/无窗的主、备档分别逐字节一致；另启进程验证 5/5，无写回变化。不是玩家实操。
- Godot 4.6.3，纯云 Linux X11/llvmpipe 1280×720：174/174，包括 11 张实际画面（五个新章入场、六次结算）；headless 163/163。固定步长口径包含异步加载等待：全程窗口 363.583 秒、无窗 155.867 秒（墙钟各 124.68、84.92 秒），第 2–6 关各自固定步数相同。两组时长均不得作为玩家节奏、目标平台加载或帧率测量。
- 可选入口：在独立空档及全新证据目录运行 Godot `--path CHECKOUT --fixed-fps 60 --script res://tools/campaign/qa_campaign_capture_preflight.gd -- --mode=main-six --evidence=/ABS/NEW_DIR/result.json`。默认点拍用于容量预检；加 `--headless` 无图。720p 点拍绘制/读回/PNG保存整段调用中位数 2.058 秒、单张中位数 1,378,714 字节；按此大小 30 张/秒、60–120 分钟需约 149–298 GB，不能直接沿用点拍 PNG 管线。下一次真实录制先验流式编码的画面连续性、音画时间轴及掉帧，再录正式入口完整出击和独立失败/重试。仍欠真人节奏和 Windows/macOS 原生验收，不发包。
- 窗口 timing SHA-256 `a1610c1787234e00348ff7a6997ba5c1186f51dcfbfd43ba4c6ed6545d85b29d`，无窗 `485720f13b6a3b1e252cf1ae1facff1773f328dd83645803f27b87d33971851f`，第六关结算原图 `8502aaddee2ae93387b9e288013c27829344d9aa9204ed420c1de3005edd29a7`。只加验收入口、记录；不改 UI、战斗、发行包。

### 音画连续录制：严格区分文件转码与实时采集
- 精确基线 `2c90ff624d2d03351b4720d4e519f1dd5e83c922`，276 个 Git blobs（271 项运行及资源、5 个继承夹具）匹配。纯云 Godot 4.6.3 Linux X11/llvmpipe；以原合成输入经菜单入 M6，拾取、瞄准右侧单发、Q 换肩、左侧单发，21/21，24→23→22 发，保留五个旧结算。使用 Movie Maker 捕获游戏 Master，不录桌面、麦克风或系统混音；实际容器 1920×1080 30Hz，固定步长并非实时录屏。
- 新预检在游戏仍写 AVI 时，`tools/campaign/tail_growing_avi.py raw.avi producer.done` 已向 FFmpeg 送入数据；未完成时观察到 MP4 10,223,616 字节、已编码 118 帧。生产者收尾退出后才原子落地 `producer.done`（内容是退出码），切勿把未写完的片段用于验收；外层仍须设独立生产者时限、原文件空间限制和隔离存档。首次用 `+empty_moov`，首次样本虽同为 253 帧，首间隔却变为 54.688ms，比 30Hz 多 21.355ms；严格门拒绝。复验用 `-f avi -i pipe:0 -map 0:v:0 -map 0:a:0 -c:v libx264 -preset ultrafast -crf 19 -pix_fmt yuv420p -fps_mode passthrough -c:a aac -b:a 192k -movflags +frag_keyframe+delay_moov+default_base_moof -g 30`，等待首片元数据再封装。
- 修正后 AVI/MJPEG+PCM 与 H.264/AAC 分别 255 帧，视频时间戳等距 30Hz、全解码，两次 48kHz 双声道枪声距游戏帧标记分别 8.167/4.167ms，转码前后未检测到额外偏移（采样精度内）。`verify_stream_capture.py RAW ENCODED game_events.json assets/audio/rifle-gun-shot-02.wav` 按实际解码的首 PCM 时间处理 AAC 预卷，拒绝旧封装、150ms 人为延迟、少帧或重复/错距时间戳；读流另拒绝无产出、超限、生产者失败及事后伪装边录边转。
- 8.5 秒内容耗墙钟约 78 秒；原 AVI 54.2MB、MP4 36.8MB。该实例只证明有界边录边转和时间轴正确，不能用现有临时文件规模、软件渲染速度或短枪声样本替代真人长录、主观听审、性能或 Windows/macOS 原生验收。下一步先为正常入口整局录制选低码率、有明确临时空间上限的方案再录，不重发已经看过的换肩片。无游戏/UI/发布修改。
- 成片 SHA-256 `b7a3cacf0c2bf8486e252601a2975c412ca9740b73a332639fdf8341f91d30e1`，校验结果 `82454cbfc31c8d9b9e4e6fb750c5e871569c3d14c8da3269d8605f6c5c17e53e`。


### 松林首关：完整输入链通过，长录仍未通过
- 基线 `12ac5ad42693b91176ee7eff85070e53b81432bd`，核对 271 个运行/资源 blob 和 1 个继承测试脚本。隔离空档，走正式菜单、实际移动与拾取、Tab 背包和真实格选中、回到同镜头、两份物资与电池、供电、驻留撤离和真实结算，再返回菜单。Godot 4.6.3 无窗合成输入 34/34，13 个有序检查点；仅一份 M1 结算，解锁 M2，另启进程 4/4，主备文件逐字节不变。这不是正常画面或真人试玩，首关也不包含完整战斗/失败录像。
- 同批次纯云 Linux X11/llvmpipe 录制把 Movie Maker 启动尺寸实际改为 1280×720@30Hz，仅用隔离显示覆盖，不改画质配置。实际进入松林并出现就绪镜头，FFmpeg 当场生成数据。进入林内后相邻观测约 0.16–0.20 编码帧/墙钟秒；整次约七分钟仅到 5 秒素材，远低于有界整段录制所需速度。只结束这次录制进程，生产者返回 143，成片门拒绝；仅保留原始诊断，不发布残片。AVI 已写 22,269,952 字节，未触 512 MiB 原录制上限，不能归咎于文件空间；这不是玩家运行帧率。显示测试覆盖已移除，272 项重新验身份无变化。
- 入场日志 SHA-256 `b12d3455a32629cb0e315bfaccbddd0c84687c64436efa95a4e969b5603b97ab`，无窗动作记录 `a901e3bcce441a2a37e1c25aab0a206da6ce69a2f0b38df574f0969f219fce79`，跨进程只读复核 `4355e1660848f3778cd660abb48db63f6cf4091cbded31ebba75014dc15f0c49`。可复用 `--script res://tools/campaign/qa_full_m1_movie.gd -- --headless-check --evidence=/ABS/NEW/route.json`（`--headless --fixed-fps 30`、全新隔离档）和 `qa_full_m1_restart.gd`（同档新进程）。下一条独立长录优先少植被的仓库完整出击，松林 30Hz 同配置不盲重跑。仅测试与文档，游戏和发行包不变。

### 仓库整局：正式入口至返菜单无剪辑实录
- 基线 `df219b8d6b51d5f62f2dbc5f83e51e42a751c023`；274 个精确 Git blobs（271 运行/资源 + 3 继承测试）。只复制靠正常输入获得的前三关存档 SHA-256 `f928536ba3972c8637b6a50c5f0abcdb0fb07b186ae573af7abf6fbb732478a8`，无传送或修改奖励。走正式菜单选仓库、合成键鼠走到原供电柜、抬开实体门、操作调度终端、驻留撤离、显示成功结算并正常返回菜单。30/30 窗口、30/30 无窗；仓库报告只发一份，保留前三关并开放泄洪渠。新进程 3/3 恢复，主备各自不改且窗口/无窗分别逐字节相同。
- 纯云 Godot 4.6.3 Linux X11/llvmpipe，仅临时覆盖输出尺寸，全段 1280×720、866 连续原画帧、30Hz、28.867 秒，实际录制耗墙钟 161 秒（约实时的 17%），并非正常游玩速度、硬件帧率或真人任务长度。AVI 93,140,168 B；边录边转 MP4 11,914,486 B，源与成片逐帧时间轴相同，FFmpeg 无插帧/掉帧，完整解码，另查八个实画情节点。音轨解码确认为静音，不计声音验收。显示覆盖已撤，精确运行输入再核通过；不改游戏、UI、主分支或发行附件。
- 录像 SHA-256 `d30b22ae50a450234405ec547fbf65ae98f6a2af01273521d9dd6161d7348293`，事件 `900f3e3e3fd8b85145c9ae263ad17774956c26a86a08de3f25a3d1f331ee9217`，解码/画面校验 `05c3b7f2452def2027d37f09cca9c616ee153bff861ab3fac2b25415ceac0f33`，时间轴 `d7c765dde3c16c6d640456bd715b8f5231ea7fa1db104c7616f5f096fe577d5b`。复用入口 `tools/campaign/qa_full_depot_movie.gd`，30 固定步长录制、隔离的真实三关档和新的 `--evidence` 路径；无窗复查时加 `--headless-check`。只证仓库一局，不补松林长录、完整战役、真人实操、声音或 Windows/macOS。

### 仓库背包：实际选中、装备与返回同一镜头
- 精确基线 `da2d067e98476007c4646bd5ea076efb095ca95b`，核对 274 个 Git blobs。复制自然进行的前三关存档。正式菜单→仓库→走到原步枪→E 拾取→Tab 打开现有半透明背包→点真实格只选中→双击确实装入主手→Tab 回到同一镜头正常移动；弹药 24/96，前序奖励原样、不推进任务、不出新结算。独立无窗与窗口各 21/21，主、备档分别逐字节一致。未改菜单、背包、镜头、动画、声效或出包。
- Godot 4.6.3，纯云 Linux X11/Compatibility/llvmpipe，合成键鼠，1280×720 30Hz 连续 416 帧、13.867 秒，墙钟约 78 秒；首帧时间 0、全解码、转码无掉帧或补帧，实际检查选中、已装备和返回三张图，音轨解码静音。精确 MP4 SHA-256 `d928e4d2604200069f1aa807a5e6147060a0fb48a2d36d7170c7221edf49159a`，窗口事件 `f052077744fd04692426559ecba14f11ec17ad5ad4be9a3e96a58d3968b8c854`，校验 `8a4df5087c1e53d8bced41bd6a5aed17c7eed49eff2a16e3138042b4b32b3f87`；选中原图 `94b9f8844b495cf494c3e497af4e67fd992986e3f152a86d8424f915732251f1`。
- 可复用 `tools/campaign/qa_depot_backpack_movie.gd`（隔离自然三关档、30 固定步长、720p、独立 `--evidence`，无窗加 `--headless-check`）。它补的是背包操作实录，不是另一条仓库完整局、真人/实体输入、整体 UI 视觉签收或 Windows/macOS 发行验收。

### 背包右栏：提高操作说明的可读性
- 基线 `663dd555afa4b5e0273ac3eba91b206c10e9fee9`。仅右栏详情文字设计字号 19→20、改用现有较亮文字色，缩小行间距来保按钮净空。不加文案、装饰、底板或着色器，不改变玻璃、界面布局、输入和实物数值。最初 22px 候选会把七行推到 249px 高、侵入既定 234px 文字框，已拒绝。
- 同一自然三关档、同一仓库镜头，合成键鼠选中并双击装备，Tab 关闭后继续移动；云端 Godot 4.6.3 Linux X11/llvmpipe，720p/1080p，前后各 25/25。两种分辨率选中/装备四组的配对图在原详情框之外均 0 像素差；框内差异 3970/3880/8789/8612。文字内容、原框和按钮坐标、弹药与主备档均一致。13 项独立布局样本（包括长武器说明、能力、任务电池）均完整可见；无武器按钮两项的原最小内容高度 253→240，不压按钮。
- 对照原比例局部图 SHA-256 `a1110afb358b5d657d307d2d13a1ce04a3b8267220766f17faf853f57a307678`；比较记录 `60b1d35a0767c49bb6c0cfccf5cf96e3f01abbbb6b4e052fcfb192153a120228`。只计两种云端实画及限定文字布局，不计整套 UI、原生设备、全战役或发布验收。不改发布包。

### 泄洪渠西高桥：实录从菜单到成功撤离并返回
- 精确基线 `c788b99fffae850112a1defade3d8596d0c50f87`，276 个 Git blobs（271 个运行/资源 + 5 个原 QA 依赖），唯一新脚本是可选测试。隔离档继承靠实际输入挣得的前四关，输入档 SHA-256 `1305365d1bf14c63b011764f0436e0c4c6709304e51d98fc74ab820f4ef2b46c`。正式菜单选泄洪渠，真实输入从南侧走西高桥，水位上涨后仍合法过桥，北侧按计时撤离、成功结算、返回菜单并开放山脊。保留前四份结算，只新增一份水道测绘报告，不提前发奖。窗口/无窗合成输入各 38/38，八个顺序检查点、主备文件分别相同；新进程 3/3 复核且主备仍逐字节一致。
- 纯云 Godot 4.6.3 Linux/X11 Compatibility/llvmpipe，原画质只临时限定 1280×720 输出。25.133 秒、754 原始连续帧、30 Hz，墙钟约 130 秒；原 AVI 67,669,668 B、边录边转 MP4 16,088,380 B，全解码无错、对齐到 1 ms 以内，无转码补帧或掉帧。音轨解码静音，未算听审。审看菜单、桥面、撤离计时和结算实画。没有改玩法、UI、主分支或发行包；不计真人、东低桥/失败局、完整战役或原生 Windows/macOS 验收。
- 成片 SHA-256 `5d5a1861b193f817872deb01a42d774a057d53077039c18641766ad130f40c37`，原画桥面截图 `77f3dce25d310112ee8f7fbe2afcad9430e21fc86b335b38405c0b2d3b522a3f`，窗口活动记录 `53b03f4744a1c7f46f4e76ed68ecb1bb2e3811dae4eca99e33c2d87da6f02ec3`，全帧校验 `cda027af6db4edf21e07175960def07a3c8389d4e89cf84f00457ac709d94359`，新进程复核 `706385d5b38011075274c56eaa63c941f69dbd42ad9568a7dc55163b3cd60523`。入口 `tools/campaign/qa_full_floodway_movie.gd`，30 固定步长、真实四关档、新 `--evidence` 路径，无窗加 `--headless-check`。
- 同轮松林录制有界对照（同云主机软件渲染、720p、真实渲染循环、无录像器、相同输入）：默认阴影下 135 秒内已打开地图，未走完入场就绪守卫；仅隔离关太阳阴影后约 69.7 秒完成入场守卫并得到 12 帧实画诊断（其中位约 2.78 秒/帧、1192 次绘制，W 移动约 0.94 m），仍不足以承担原配置长录。这说明关阴影确有诊断价值，不能推断原配置对等帧率或唯一瓶颈，也没有把关阴影带入生产。日志 SHA-256：默认 `319c3aeb67a842f0bcc4f54890872cd7fe869840aeaec741ccddab3411a1d58b`，诊断 `84612ac661485daad6ffc74a26b90158d8794040126cdaf1ced1e7b7f3b2c32e`。不再反复跑此云软件基线；原画质松林长录与原生平台待独立真图形条件。

### 山脊 M6：首次成功局从选关、守点到撤离的连续有声录像
- 基线 `85fc80b07a131ffb23f17e7b149c3d07c3a662e6`；验证 275 个原 Git blobs（271 运行/资源 + 4 QA 依赖），Godot 4.6.3 官方构建。复制实际获得的五关档（SHA-256 `ee8de08b2d2dec1ffe737806a0e15abcf9164df3b1af88e2276c44196289b449`），正式入口鼠标选关、WASD 走到步枪、单 E 拾取、5 装备。不注入任务、伤害或存档；实际输入含合成键鼠与既有镜头对准接口。两波分别 2/3 名侦察兵，真实命中 10、实际扣弹 24→14，无换弹；持续守点 18 秒前不完成，无提前发奖。经北出口计时撤离，保留此前五关、本关只发一份中继记录，正常返菜单显示主线 6/6 与可选支线。窗口/无窗各 46/46，八个顺序标记及十个逐次扣弹；新进程 3/3，主、备文件分别对齐且复开逐字节不变。
- 纯云 Linux X11/Compatibility/llvmpipe，正常画质、只暂限输出 1280×720。全程无剪辑 1105 帧、30 Hz、36.833 秒，录制墙钟 261 秒，非玩家帧率。147,859,650 B AVI 边录边转；逐视频包时间轴无补帧、掉帧；整片实际解码无错，审看菜单、入场、两波战斗、守点和结算画面。原样本 `assets/audio/rifle-gun-shot-02.wav` 对齐每次实际扣弹：raw PCM / AAC MP4 各匹配 10 处起声、每次左右声道均有信号，最大音画事件差 10.833 ms，转码新增偏移 0.000 ms。无重新配音；不是身体设备或主观听审。
- MP4 SHA-256 `51c574981a0fa5c5458d39d7f9c549c5703dfaba1190c41bb649a1bad21adace`；第二波同一录像原帧 `5a13a36257d82de6ea0a114d8cf404584a2333706ba1d3df78ceb4eea0dbdcc4`；窗口记录 `beab5569b9d510b8229a7f6330609fce8adbb6e17c0f18565eacf9d41d8931be`；音画核对 `f3d6037ded5eede12b2cd31856e2239e59b8836fe3718368cecfcf7f8de3fb6a`；复开 `aab9a2e20427c094f24027a7520c1c2d5a201892048b1d0391106b3a89ecf3ad`。现有流式验证默认继续要求两发；本整局明确用 `--route sortie`，分开检查源码命中、无换弹扣弹链、每次可识别音频起声与保存结算，保留实际 AAC 解码时戳门，不放宽旧两发门槛。
- 仅可选测试与记录、无需改生产；这是一次 M6 首次成功局，不是失败重试、完整六关长录、实体操纵、Windows/macOS 正式验收或发布包。沿已有准确可复查路线，分别补尚缺失败/重试全段、原画质地图及平台门槛。

### M4→M5→M6：真转场、同档连续有声实录
- 精确基线 `1db5813e4bb2309a25e074d3394ecdf99ceae18f`；271 个运行/资源及 12 个继承 QA 输入按 Git blob 核实；从实际挣得三份结算的档副本起步（SHA-256 `f928536ba3972c8637b6a50c5f0abcdb0fb07b186ae573af7abf6fbb732478a8`）。正常菜单出击，仓库实际供电开门和调度撤离，经正常「下一关」淡出、淡入到泄洪渠，西高桥越过湿流并撤离，再经「下一关」到山脊。两次转场原场景释放、接续镜头就绪，恢复走动；中间从不回菜单。山脊拾枪、两波守点、北口计时撤离，最后才返回主菜单。真实活动源链为合成键鼠与既有瞄准测试接口，不写任务状态、不塞奖励。
- 窗口/无窗口各 99/99，13 个有序标记，保住原三份且每新关只付一次，精确六份奖励与主线 6/6；新进程 5/5，窗口/无窗口主备档分别相同，复开均逐字节不改。正式画面仍看到局部世界物资文字靠近并出画，未扩张宣称整体 UI 净空或画质通过。
- 实际云 Linux Godot 4.6.3 X11/OpenGL Compatibility/llvmpipe，无剪辑 1280×720、2900 帧、30 Hz、96.667 秒；墙钟 614.8 秒，不作实机性能指标。AVI 342,403,790 B 原相邻帧边录边转，完整解码、逐帧时间轴通过。山脊 24→14，原 PCM 和 AAC 两份均匹配十次原枪声，左右声道有信号，最大扣弹对应误差 10.833 ms，转码新增偏移 0；不是主观听审。
- 成片 SHA-256 `f841e03c612e3982e66035cf0c1b9b7ef23d7f9284cc41ddc2f99a484d2ead07`；转场前后拼图 `b979240292e58c266b3e9ae11dd10df6bb667382fe9c74d3e2185cfaab9a7c01`；窗口回执 `e9d4bd2797625b2f90843ce3fa34eb803373d5116cf30da1410eb42bfa4d9936`；音画校验 `1e07ed7ce4b9d9622b835db5a4ff95ae0d28dffe6bb6bb9e5588d7c9ab48c589`；复开回执 `e3f396708226614beeef169b793d211f23aaa2536c4d768fbd005d15d5292be8`。入口 `tools/campaign/qa_late_campaign_movie.gd`、30 固定步长、原三关档和新证据目录。原始录制与流读均设 512 MiB 限额，转码不重排视频包；渲染配置还原，未改生产。
- 这段只证最后三关直接衔接，不是空档全战役、失败重试、真实时长、人操或 Windows/macOS 原生验收。主分支、原 v0.0 及发布包不动。

### 泄洪渠拾取：去掉三处遮画面的重复标签
- 证据为 M4–M6 连续录像原 AVI 第 1376 帧（约 45.87 s，SHA-256 `7f4efcc4b170d8a38cdd234a7bc681a15e5a82fd96fc47ddba22719dd12a556c`）及相邻 1358–1388 帧：刚进 M5 向西走过场地时，裂光剑、断层斧、脉冲长矛的两行训练场字牌在画面下缘放大/裁切。不是通用 HUD、路标或小地图；场地已移除的盾牌字牌不回加。
- 原版和候选仅在 Floodway 的三份嵌套 Label3D 生存不同，模型、可达、原小定位与 E 拾取提示不动。纯云 Godot 4.6.3 X11/llvmpipe 720p 与 800p 各原 25/25、新 21/21；独立无窗原 21/21、新 18/18。标志存在/内容及诊断抓图检查不同所以项数不同。原片同向近程复现，原版单独隐藏这三牌也消去大字；运动停帧跨渲染有角色/阴影差，不声称全画面逐像素对齐。近处仍显示断层斧「按一下拾取」，合成一次 E 进包且只触发一次。拾取后两分辨率配对图均零像素差，主备档分别逐字节一致。继承西桥实走、涨水、结算回菜单两版均 36/36，主备档同样一致。
- 同方向实画对照 `5e9d0e1ad6ebba9a8340c7cf45952034dcfac3d1404942b94140db09f64ae311`，比较记录 `d25894282e9708e93fae0d60f25a098cc00b1780afbf8bfe845ce606f539d86f`。只核泄洪渠指定三处显示及实际斧头拾取，不泛化其他场景或另外两件实际拾取；未重录三关、未改主分支/版本/包。


### 2026-11-28 · 大厅任务文案精简
- 仅修改六个主线任务与山脊支线的一行目标，保留方向、东侧低桥等退水的条件和撤离点。不改菜单布局、玻璃样式、操作、关卡、存档或发行包。
- 使用已完成六关的隔离档，经训练/松林和任务翻页控件实测全部八个条目。Godot 4.6.3 Linux X11/llvmpipe，720p/1080p 各旧 26/26、新 55/55；独立 headless 旧 18/18、新 47/47。训练场画面相同，其他仅目标文字像素变化；新目标均一行无裁切，主/备档逐字节相同。为合成菜单输入，不是原生平台或玩法验收。泄洪渠实画对照 SHA-256 `19855f6d10fee9f4484ac105e6b573577e27d5543230a35c8eb57343d0357135`。


### 山脊守线：真实败退、重新出击、通关（2026-11-28）
- `364eb93` 的 269 个运行资源加 5 个原测试依赖按 Git blob 核验，新增可选录制夹具为 `a2c168a`；无生产脚本变化。五关已获奖励档正常出击，被巡逻敌人击败，未注入伤害或存档故障。失败结算有普通返回按钮；正常回大厅再出击，重置生命、敌人、波次、计时。第二局取枪、两波防守、北口停留撤离、成功结算后回菜单。
- Godot 4.6.3，云 Linux X11 OpenGL Compatibility/llvmpipe，一镜到底 720p/30，共 3,153 帧、105.1 秒；两版合成输入各 66/66，重开 4/4，窗口与无窗主备档逐字节相同。首局 sortie-6 无奖励、次局 sortie-7 只发一次，保留前五份奖励。10 次弹量扣减与原 CC0 枪声音轨逐一对应，原片与编码的最大偏差 10.833 ms、转码无附加漂移；非主观听审。
- 败退画面约 1:07，重新进入约 1:13，成功弹出约 1:41。母版 SHA-256 `16e0d4bb9cdc4fb5326f5f2a59d6c91c40f730498520956ede363230134d2bc3`，失败原帧 `47cb9867f40c89639471657e413b2210c241829ef76a6488c4d1f88115ef3874`。这是单关失败与重试云实画，不是整战役、人操、硬件性能或两平台发行验收。原 v0.0、main 和交付包未改。

### 2026-11-29 · 长录格式和完整性预检（不改运行时）
- 精确 `3c3b4a2`、274 个跟踪输入、原山脊正常菜单和实际挣得的五关档，Godot 4.6.3 云 Linux X11/llvmpipe 720p/30，46/46，成功结算回菜单、独立重开 3/3。只验证录制链，不重报同一关，不当全战役、原生平台或人操验收。
- 原生 OGV 两路正确结束：917 解码画面和 185 个明确编码的重复画面时隙（含尾部 12 个），Vorbis 48 kHz 双声道每声道 1,763,200 采样。不能用透传时间戳的普通 MP4：它只得到 917 帧；首个 CFR faststart 方案又因编辑列表丢最后一帧。核原容器全部重复时隙后，按其准确帧数展开重复帧，再用分片 MP4，完整解码 1,102 帧、30 Hz、36.733 s，不插值。10 次扣弹对应原音每发均存在，最大差 10.833 ms、转码新增偏差 0，不替代主观听审。
- 新 `tools/campaign/verify_ogv_capture.py` 按 Ogg 分页、解码时戳和音频采样核原件，可选核 CFR MP4。真实原件/复核视频通过；独立负例拦截错误 24 Hz、截断原件和只剩 90 帧的 MP4。完整解码、真实动作事件和音画相关性仍单独核。本次原件 84,693,515 B（SHA-256 `9ed46ce58c8632e513c6402b1be02294314ba0e9fcfc26235c41da9b50c256ef`），MP4 48,864,408 B（`e8e88c6c2f4211df953d6d8f523b1c5232b7eb576cdf6c4ee80edf70db5e83a1`），通用验证回执 `063beb8442fbd115a1647530aaea6ccf737273bb9b5d5d18c5ff38b64885f241`。
- 原生 OGV 绕过 AVI 容量上限但不绕过磁盘，山脊本段仍约 2.306 MB/s。长录前先在已核可用的云图形环境测原画质松林与磁盘预算，保留完整战役与双平台验收门槛。不改生产、画质、用户设备、旧 v0.0、main 或任何包。

### 2026-11-29 · 泄洪渠：退水进东低桥，涨水前段完成同局撤离
- 精确开发基线 `e70b3c1` 的 276 个运行资源与继承测试输入逐件核验，从真实前四关已结算档独立复制。正常点选任务、合成 WASD 到南岸，实等退水再入东桥；不修改时钟、角色位置、路线或存档。水开始上涨时第二段仍有效，HUD 提示已上桥继续通过、小地图指东桥远端，在进入高流量前约 0.567 秒踏完第三段；随后北岸出口驻留、结算一次、回菜单出现山脊。无提前发奖，回读保留前四份奖励且只有一份新报告，窗口与无窗主备档分别字节相同。
- Godot 4.6.3，纯云 Linux X11/OpenGL Compatibility/llvmpipe 软件图形。一镜到底 959 帧、720p/30、31.967 秒，真实窗口和独立无窗各 43/43，重开各 3/3。源 AVI 原音轨全静音，MP4 无声、完整解码无增删帧；抽查退水灯、桥中涨水提示、抵达远端和结算。约 0:16 入桥、0:20 涨水继续、0:27 结算。原 AVI SHA-256 `01a2d2eaa9026a8a9acba9eed99ba4ef37b14cc8d2bc4abf6eee020400a2e09f`，MP4 `539d0e1b0a93b975388c113152ae868ee111f5f657c0f524f0a322cb4999bfb9`。不同于已交付的西高桥和之前东桥失效；非实体输入、听审、完整战役或原生平台验收。仅复验夹具和记录，不改玩法、UI、主分支或发行包。

### 2026-11-29 · 机械角色：1.5 米攀台，修正穿模与悬空支撑
- 从正常大厅选择机械骨骼进入训练场，常规合成 W/D/W+Space；对 1.5 米 ServicePlatform 的三条横向起步线路测真实刚性手/指、前臂、头颈几何，每线 71 个最终姿态。原版同中心路线见左手穿头颈和台沿、左前臂及右手穿台。首候选只消交叉却让右手悬空约 6–7 cm，未采用。
- 只对可选机械骨骼的 MANTLE 作呈现修正：左手绕头，调整双掌的方向和实际 IK 目标高度、左肘绕台沿。保留人类和调试方块机器人条件，未改胶囊/关卡/存档/镜头。三条已测线路手/前臂与台/头颈的非共面交叉均为 0；原支撑窗口最低手部顶面间隙左约 1.38–13.26 mm、右约 0.37–9.05 mm。原与新中心 71 样本的角色位置、状态和原始腕目标逐样本一致，攀上后正常落地 y=1.5009。独立人类 71 样本皮肤比较逐字节一致；不泛化其他台高或全身几何。
- Godot 4.6.3，纯云 Linux/X11 OpenGL Compatibility/llvmpipe，旧与新原镜头/诊断侧面各 62 个真实 720p 连续采样（采样每两步，30 fps，无声）；核手贴台和释放后上台。原镜头新片 SHA-256 `1a8f7fdbe6c1784429e72e350d82664e363260b0754a5af2d684e24631d4d3a2`，侧面前后 `6553bf62a15d949336661e783c05fad1afb51bc48d5ef3b13c263e2b245fc718`。附可选 QA 夹具和可复核的刚性几何分析，原版严格支撑门限应失败。未做真人实体输入、原生平台或发行验收。无包、main、v0.0 修改。


### 2026-11-29 · 泄洪渠：过桥后不重复报撤离方向
- 东桥过完三段，原 HUD 已显示「穿越已记录，前往北岸出口」，又临时重复一遍。只移除该事件的重复 HUD 文案，原目标一直可见，下一行恢复实际操作「北岸出口内停留撤离」。不改涨水提示、路线、地图、计时、结算、其他提示或布局。
- 基线 `0037423` 的 276 项运行/资源及 QA 输入核对，使用真实前四关结算档的独立副本。正常大厅→合成 WASD 等退水、过东桥、北岸停留、结算、回大厅。纯云 Godot 4.6.3 Linux/X11 OpenGL Compatibility/llvmpipe，720p 旧、新各 49/49；独立无窗各 46/46，重开各 3/3。旧、新主/备档分别逐字节相同，前四份奖励保留、第五份只发一次。
- 三组同机位真实图：桥中涨水与出口停留全图逐像素相同；刚过桥差异仅第 2 行文字（x=39–179、y=53–64）。全幅对照 SHA-256 `3654923a18c746923bac8199a20fabe21c5b6557fe6fa505352efea3d0a9192f`。不是全关录制、实体输入、原生或发行验收；不改 main、v0.0 或发行包。


### 2026-11-29 · 山脊守线：传输完成即显示撤离三秒
- 仅删主线 `ridge_defended` 事件重复的完成/方向提示。原完成目标、绿灯、北口标记和战斗提示不动，原「在北侧撤离点停留三秒」直接显示，不等旧提示 2.8 秒。未改支线扫描、计时、结算或界面布局。
- 基线 `942afca` 的 277 项运行资产和 QA 文件逐个核对。真五关档副本，正常大厅→装备→合成键鼠两波防守→北口计时→一次结算→返回。无窗两版各 47/47，重开 3/3，主备档字节匹配；改版真实云 Linux Godot 4.6.3 X11/llvmpipe 720p 48/48、重开 3/3（10 次扣弹，保存同无窗）。原版真实窗已到同位置、同镜头、亮绿灯且已启用北口，后段到出口时达到时限，不能算完整原版窗口通过。
- 两张实际渲染整图差异只在左上第二行 x=40–179、y=53–64。对照 SHA-256 `ddbc2fb01eafdb25f4f1c25fc69427f0b5c519d2cbd0e86df1f2912521cc9609`。可选实测夹具不接生产路径，非新录像或真实硬件/发行验收。


### 2026-11-29 · 山脊干扰源支线：采样后直接提示撤离三秒
- 只删除支线 `ridge_signal_sampled` 的重复通知。原「样本已下载，前往北侧撤离点」、绿灯和路线标记保留；立即恢复下行「在北侧撤离点停留三秒」。干扰装置、短按/长按判定、真实采样、倒计时、结算和主线未变。
- 精确基线 `ef4074f` 的 280 项运行/测试输入。用实得六关的主备档正常大厅出击：先试北口无提前结算、击停干扰装置、短按不提交、实际按住采样、北口计时、只发一份支线档案、回大厅并重开。Godot 4.6.3 Linux 云 X11/llvmpipe 1280×800，两版各 66/66；独立无窗各 57/57；重开各 3/3，两版主备字节分别相同。云回放为合成输入、阶段实画，不是完整视频或原生验收。
- 同机位两幅原画，HUD 像素变化只在第二行 (x 40–157, y 93–104)，画面底边另有 40 个景物差异像素；不称全图像素相同。对照 SHA-256 `0ba3eeae7414c71525589a61195f6e8afbb00ac702a926c7f4c46d114e5f5fd6`。不改 main、v0.0 或发行包。


### 2026-11-29 · 默认人类单剑：训练场真实 30/60 画面
- 精确 `40f0f48` 的 271 项运行与测试文件；默认人类从真实大厅进入原训练场，合成 WASD 走到裂光剑、原有长按 E 拾取、数字 1 装备、走到原标线，使用既有测试镜头接口对准。合成两次普通左键命中原训练假人，攻击 ID 1、2 和命中 ID 1、2，连击结束回空闲。无传送、直接装备/伤害、改体力或生产代码。
- 云 Linux Godot 4.6.3 X11/llvmpipe 1280×720：30/60 实画各 12/12，独立无窗各 12/12，物理均为 60 步。完整独立原帧各 60 和 120 张。首个攻击记录起步后 30/29 物理步首次看到命中，第二次均相距首攻击起步 70 步。输入采样相差数步、起始站位略不同，不是同姿态逐像素或跨硬件帧率验收；仅不复现本路径漏砍、吞连或额外伤害，不据此改原动作、放宽旧 30 Hz 每帧位移检查或宣称通过全近战。
- 0.5 倍双画面 MP4 240 帧完整解码，无声、无插值，SHA-256 `7582b23d8ea32bbcdbe454f523579a552d02cf1b2bf84b194090f0c16a23566c`；原序列和每步摘要 SHA `4b103f7d460ac78d7774d5499440cce45fcae2c6f78d2b7aa693b53d0f85a279`。可选夹具，可用独立档和环境变量 ARC_TRAIN_FPS=30 或 60、ARC_TRAIN_SHOTS=已存在目录、--fixed-fps 对应值、--evidence=回执路径。未做实体输入、硬件或发行验收。


### 2026-11-29 · 发行准备：对实际压缩包逐字节核对署名附件
- 旧 v0.0 工作流只复制许可证文本及少量说明；未复制 THIRD_PARTY.md 所列的森林来源收据和枪声音频来源记录。新增独立工具：`python3 tools/campaign/check_distribution_notices.py stage <源码目录> <Godot官方声明目录> <打包目录>`，生成 ZIP 后用同样参数把 `stage` 改为 `verify`、最后参数改为 ZIP。开始前从同一构建提交独立核对源码；Godot 声明必须与固定 4.6.3 官方文本匹配。工具不触发工作流、不更改旧发版逻辑。
- 固定 `50be559` 的 16 个仓库署名输入和 2 个 Godot 官方输入逐一匹配。云 Linux 上只做署名测试 ZIP：首次和重复放置、压缩后 18 份逐字节校验通过；分别拦截漏森林收据、漏音频说明、音频说明篡改、路径大小写冲突、外套目录、链接替代、异常相对路径及覆盖冲突。未生成或修改可玩包。
- 此门只核随包署名及来源记录；不替代 PCK 中历史预览排除、完整游戏和 Windows/macOS 原生验收，也不授权分发历史参考图。main、v0.0 与旧附件不动。


### 2026-11-29 · 发行准备：三预设的实际资源包与 22 项随包声明
- 复用现有 `desktop_notices.py` 的 15 项素材名单，在新校验器统一为明确的 22 项（加入 Noto 子集、KayKit 枪姿参考、Quaternius 枪械及近战来源 JSON；保留两份参考说明），不改旧工作流。实际归档的每份声明与固定来源逐字节一致；四个 JSON 分别漏带的对照均按对应路径拒绝。
- 核对 `6e95020` 的 275 项运行、导出和 QA 源文件，固定官方 Godot 4.6.3 云 Linux。实际执行 Linux x64、Windows x64、macOS Universal 三预设的资源导出，各 66,420,844 B、306 项，逐字节相同（SHA-256 `5ed050bad136c7edf6abf8ec70c083c0b4477c1cbe07f20ee37de9c4b41a91c0`）。三套各查齐八个必要资源路径，七项仅供参考的预览及其导入文件不入包。
- 单份内部资源核验 ZIP（无可执行文件）CRC、22 项声明、解出 PCK 身份与内容均通过，ZIP SHA-256 `319e4cbf2f15fc18c24cf769317934a67c026cc50586a582246042e6a0df50b3`。用独立空配置、无源码工作目录，从解出的资源包通过 Godot 无窗主菜单启动并正常退出；未实际出击或验证 Windows/macOS 可执行文件、签名和原生游玩。未上传资源包或发布，不改 main/v0.0。


### 2026-11-29 · 暂停菜单：正常输入、镜头反馈与重开
- 固定 `1f93160` 的 269 个运行输入。正常大厅点训练与开始，合成 Start 暂停。实际焦点依次为「继续行动」→右：「反转垂直视角」→上：灵敏度滑杆；A 切换一次，滑杆右四格 2.2→2.6，下、左回「继续行动」，Esc 回同一训练局。没有调用设置 setter、强制焦点、直设镜头角度或打包。重开独立同档确认界面值与相机，未产生战役存档。
- Godot 4.6.3 云 Linux X11/OpenGL Compatibility/llvmpipe 1280×720，实际渲染两进程 19/19、12/12；无窗独立 15/15、9/9。相同 6 步右摇杆脉冲的 pitch −0.078703→+0.078703 rad，重开 +0.078703；相同相对鼠标 Y=30 在窗口 −0.066→+0.078 rad，重开 +0.078。无窗不测鼠标捕获。重开暂停原图 SHA-256 `fb014641ed279217f5a1fe7af57b4a0de4e9181807aedbc32ac82bfd8494bab5`。
- 可选 `tools/campaign/qa_pause_camera_controls.gd`：独立空 HOME/XDG，显式 `ARC_CAMERA_QA_ISOLATED=1`，Godot `--fixed-fps 60 --script res://tools/campaign/qa_pause_camera_controls.gd`；第二进程用同一隔离目录并加 `ARC_CAMERA_QA_RESTART=1`，可设置独立回执与窗口截图路径。只新增复验，不改 UI、摄像机或发布包。非实体外设、可执行发行包或 Windows/macOS 原生验收。


### 2026-11-29 · 训练场：冲刺、滑铲接跳和落地恢复
- 对 `f26a554` 的 270 个运行与固定源文件逐项核对。从真实大厅点训练与开始，默认人类由原出生点用合成 W+Shift、单次 C、单次空格、落地后 W。没有直接切状态、移角色、改镜头或碰撞；滑铲降到 1 米，空格只产生一次 `slide_jump`，实测升高约 0.394 米，恢复站立后继续行进 1.25 米。
- 云 Linux Godot 4.6.3 X11/OpenGL Compatibility/llvmpipe 1280×720 和独立无窗各 11/11，两次路径关键数据一致。46 张实际连续采样原帧，每两步一张，源 30 fps；交付以 15 fps 播放（0.5 倍，3.067 秒、无音轨、无插帧、完整解码）。抽查冲刺、滑铲、起跳、着地和续跑。视频 SHA-256 `741f0541828fc19bacf54a2d73841c2d9b1c7c5321f5a5eb12a1fd6aca4f0787`，窗口回执 SHA-256 `5dfee42fce5947a84c85b38d168a5650d75a28e6927c927358ff4b9a5cb13bdb`。
- 可选 `tools/campaign/qa_training_slide_jump.gd`；独立 HOME/XDG、`ARC_TRAIN_SLIDE_ISOLATED=1`、`--fixed-fps 60`，可用 `ARC_TRAIN_SLIDE_FRAMES` 指定已存在原帧目录及 `ARC_TRAIN_SLIDE_RECEIPT` 输出。仅本路线实际动作实画，不是坡地、负重、原生设备或发行验收。没有玩法、UI、主分支、旧包或发行修改。


### 2026-11-29 · 实际桌面候选包：首次打出三个可执行归档
- 固定 `e678f3eb9eea20e2c68786918f685bb99b4d45d7`，逐个核验 274 项源码、素材、预设和工具，以及单独固定的松林来源回执；Godot 4.6.3 官方 Linux 编辑器和完整模板按发布 SHA-256 核验。没有改项目名、预设、签名策略或生产代码。
- 真实 release 导出 Linux x86_64（ELF）、Windows x64（PE32+ GUI）、macOS Universal（Mach-O x86_64 + arm64）。三个 ZIP 均通过 CRC 与 22 项署名逐字节核对，实际内置 PCK 各 66,420,844 B、逐字节相同，SHA-256 `fb641acf0ce32fd5ba8a313868410c86dfa81f950fbc3c0b5e17501c65b4b80e`。以下为内部候选，不是已经发布的作品：
  - Linux 91,927,411 B：`191df1830329ba81833c3cc367cd1e201b6e484c1ad6edabbb3032da959eed53`
  - Windows 100,766,397 B：`dc18d91feb5d51ec19633361d085240a22a929ccd749747d39717156742f2586`
  - macOS 127,248,392 B：`1a8cbb261fca56840f5df9ff26d27c6412417bda1fde124f4236a933bae73af0`
- 从 Linux ZIP 解出后，不用编辑器或源码，空档实际启动到菜单（训练场、松林溪谷、默认人类），未产生战役回执。另一个隔离配置用实得六关主备档副本，正常启动显示「主线 6/6 已完成」及后续任务入口，退出后主备文件 SHA 均不变。实际画面为纯云 X11/OpenGL Compatibility/llvmpipe 1280×720；空档试验使用的外部脚本没有产生回执，不能算脚本断言通过，首启窗口有 ALSA 回退；旧档普通启动使用 Dummy 音频，只有 VSync 警告。未验听审、旧视角设置、局内连续游戏或目标平台表现。
- Windows 未签名，macOS 预设是临时签名且未公证；两者只核归档和二进制结构，没有在原生平台安装、启动、出击和结算。全战役连续实录及两平台真实验收仍开放，未公开上传或改动 main、v0.0 和任何发行资产。


### 2026-11-29 · 原生候选后续：仓库首通结算与重开档校验
- 新工具 `python3 tools/campaign/verify_depot_first_clear.py <出击前快照目录> <结算退出后快照目录> <重开退出后快照目录>` 只读已备份 JSON。每个平台从同一真实三关档另复制独立测试目录，校验原候选 ZIP，走普通菜单→仓库供电→经过真闸门→发报→北口驻留→结算→正常退出重开。空档启动、旧六关进度显示、首通奖励是不同检查。工具不启动游戏、不发奖，也不以档案替代同包原生画面。
- 工具比对原三份回执、只新增一份仓库撤离回执及一件调度清单、泄洪渠新解锁；主文件无活动出击，备份仍是确认撤离但未发奖的上一代，重开后主备 SHA-256 分别不变。
- 用旧纯云真实三关种子和仓库已结算档验证算法；既有独立重开回执确认原主档 SHA，验证器的重开备份测试用相同参考副本。八个人造负例全部拦截，包括丢解锁、改旧回执、重回执、重复发奖、未确认撤离与重启后主/备写入。输出 SHA-256 `902d6acef96f00d52fcb41539ade1aafdec69098e4cba62b41432ec22d9558d2`。没有新录制、Windows/macOS 原生实测、生产、发包或 CI 变更。


### 2026-11-29 · 训练场：人类与机械地面翻滚实画
- 固定 `336f8fb` 的 270 项源码/素材和继承测试输入。各自独立档，从正常大厅进原训练场，第一组默认人类，第二组点选机械骨骼。正常合成 W 和一次持续 V，超过冷却仍只进入一次 ROLL；两者各 36 步，胶囊最低 1.00 m，向前约 2.952 m，角色物理全程触地，恢复站立后再走约 0.858 m。没有设置姿势、角色位置、镜头或其他生产数据。
- 云 Linux Godot 4.6.3 X11/OpenGL Compatibility/llvmpipe 实际 1280×720，人类 12/12、机械 13/13，独立无窗各同，窗口两份回执 SHA-256 `fe4edff8e322f6efe0431367f87d9d230b732afce60a294323bad017463beceb`、`40e31a2c5677a2dd1eff460ac2359357f5815d4fdf7dba2e6826649de3162c0a`。各 56 张每两步采样同机位真实图；左右以 15 fps 半速并排 3.733 秒、无插帧无声、完整解码。视频 SHA-256 `8fb5259ec856da97f7f9dbf6977b8de8e8249d9a99702f6803f90122bc1778a0`。仅本平地操作和起身实画，不对手脚穿模或动作观感作全面验收，也非实体外设、完整战役或原生发行。
- 可选 `tools/campaign/qa_training_ground_roll.gd`；独立 HOME/XDG、`ARC_TRAIN_ROLL_ISOLATED=1`、`--fixed-fps 60`；`ARC_TRAIN_ROLL_MECHANICAL=1` 用实际按钮换机械，可选 `ARC_TRAIN_ROLL_RECEIPT` 和已存在目录 `ARC_TRAIN_ROLL_FRAMES`。不改生产、主分支、v0.0 或包。


### 2026-11-29 · 山脊：暂停打断换弹，回场只接收新按
- 固定 `242578b` 的 270 项运行输入及四项原测试源码；独立真实五关档，从正常大厅第六关入口、WASD、单 E 拾取、5 装备和单 LMB。实测 24/96→23/96；R 到 24.5% 进度时 Esc 暂停，不转弹；实际点击「继续行动」，仍按住 R 不补弹。松手再按 R，完整一次换弹至 24/95，HUD 与枪一致，无第二发或结算，出击后的主备档均不改。
- 仅修测试中已过期的 `RESUME` 检索，改用真实可见「继续行动」，不改运行 UI、按键、动画或枪械。原测试 20 项仅在过期检索处失败；候选暂停/跳跃/收起模式独立无窗分别 25/25、25/25、27/27。云 Linux Godot 4.6.3 X11 / OpenGL Compatibility / llvmpipe 1280×720 窗口 27/27，只见 VSync 警告；不是实体输入或原生硬件。
- 本段 204 个游戏画面样本（186 不同），30 fps、6.800 秒无声、无插帧、全解码；恢复按钮输入送达期间有短采样间隔，非完整战役录像或手部穿模验收。MP4 SHA-256 `6face870b39300993f69c98d1e09f02d3560baf790423388625b7a7aa86537ee`；窗口回执 `ac0e7554f0b41b1ca43dbdd7d428191368801a30292bd0fdc76a42fe0e32a9b3`；样本时序 `9aafa7858c1333ede5ed563019925b8bc2475aa8934ca49230f7311af0f850e6`。
- 可选实画复验：独立 HOME/XDG、`ARC_RIDGE_RELOAD_ISOLATED=1`、`ARC_RIDGE_RELOAD_FRAMES` 指向空目录，固定 60 步运行 `tests/test_ridge_reload_input.gd -- --mode=reload-pause`。未修改 main、v0.0、现有发行包或工作流。


### 2026-11-29 · 山脊开场目标：一行说明进入即传输
- 精确基线 `d49954d`，270 个运行输入与四个原复验依赖。把山脊主线开场的「进入中继区，开始传输」和重复的「进入平台后自动开始」合成「进入中继区即开始传输」。只改该阶段的两个字符串；暂停菜单和局内 HUD 同源，按钮、布局、支线、实战计时和结算不变。
- 云端 Godot 4.6.3 Linux X11/Compatibility/llvmpipe 1280×720，实际入口、Esc、可见的「继续行动」和正常走进中继区，前后各 20/20；独立无窗各 17/17。HUD 变化仅 (40,32)–(140,65)，暂停仅 (92,191)–(227,244)。进入中继区确实自动开始第一波，显示 2 名敌人及 18 秒，第一波原 PNG 逐字节一致 SHA-256 `168d97cef3e24c46bff1d8751b1e24131ee8f7025d4a20915c1506db465a920f`。
- 原完整山脊流程无窗前后各 43/43，含两波、撤离和结算返回，主/备档分别逐字节相同。截图对照 SHA-256 `ae2565e80ef7fd42b06f6c790bff944a370731fdaf8e487c1ec7038d7a0624bb`。仅此项目此关文案及原流程，不是实体设备或发布包验收；主分支与旧包不动。


### 2026-11-29 · 发行前核对：下载文件和内置资源绑定到同一构建
- 新增只读 `tools/campaign/verify_release_archive_identity.py`。对 Windows 和 macOS 各自从同一冻结构建记录取完整提交、最终 ZIP SHA-256 与内置 PCK SHA-256：`python3 tools/campaign/verify_release_archive_identity.py <windows|macos> <下载ZIP> --revision <40位提交> --zip-sha256 <ZIP哈希> --pack-sha256 <PCK哈希>`。校验同一打开文件中的 ZIP 和唯一指定结构 PCK，不提取或执行任何文件。预期源提交是由冻结构建记录提供，不由 ZIP 哈希反推。
- 在纯云 Linux 用固定官方 Godot 4.6.3，逐项核对 `391adc3` 的 275 个输入，实际从三个预设各导出 66,420,828 B 资源包，306 条目逐字节同，SHA-256 `6857b56359e3d5f2d069fe987b99e113374da0e32ef1bb8f69007e281032c221`。已有资源检查全部通过；Linux PCK 在无源码的独立目录用原引擎无窗启动并正常退出，非可执行包。只换回旧发行候选所用源脚本后在同一工作区单独导出的旧文案对照包，在所有成员中仅 `scripts/maps/ridge_mission.gdc` 的原始内容散列改变；该对照不是上轮发行 ZIP 或其 PCK 的字节复制。
- 两个仅作测试、无可运行程序的 ZIP 容器装真实新资源各验证通过；八个拒绝项通过，包括下载 ZIP 哈希错、旧源码对照 PCK 被装进结构正确的容器、两种错误 OS 结构、重复 PCK、路径大小写冲突、父路径成员和符号链接。签名、公证、22项材料声明、默认安装启动和原生仓库首通结算/重开仍需对最终下载包另外复测。本次没有重打可执行包、触发 CI、改玩法或发布。


### 2026-11-29 · 训练场：实打格挡与放下盾牌后受击
- 固定 `c0c07d2` 的 270 项运行素材与原测试依赖，共 271 项。独立空档从普通大厅进训练场，默认人类用 WASD 到原盾架、长按 E 捡起并实际装备盾；走到真实训练器、右键举盾，T 启用原挥击循环。只用现有镜头对准测试接点辅助转镜，不设置人物位置、姿态、伤害或出击进度。
- 同一局、同一位置，第一棒盾挡吸收 100，生命仍 1350，扣体力；松开右键后下一棒实际扣 100 生命至 1250，未产生第二次格挡。原 HUD 分别显示「格挡 · 吸收 100 / 100」与「训练命中 · -100」；按 T 关闭训练器，未写战役存档。
- 云端 Linux Godot 4.6.3 X11/OpenGL Compatibility/llvmpipe 1280×720 和独立无窗各 16/16，同一序列状态一致。两个接触之间连续采样，共 51 真实帧，15 fps、3.400 s、无声、无插帧、完整解码和关键画面审看。视频 SHA-256 `6f61106af4a8421c9476ef5c3e741949a8e835171c6581435c9a12eafd8c640d`；窗口 `4713dddbb3a347a47ad134c541cbffac6b15cb8cd5b3b5a2d2db5243a7f8ff8e`；无窗口 `39c9388f3bff64280ebf344eb0cb740038f7ab6a1a4c42cdd471d81e20403fb2`。仅正面单次格挡与放下对照，不代表整个动画、实体设备、完整战役或发行包验收。
- 可选 `tools/campaign/qa_training_shield_contact.gd` 使用隔离 HOME/XDG、`ARC_TRAIN_SHIELD_ISOLATED=1`、固定 60 步。窗口可用 `ARC_TRAIN_SHIELD_FRAMES` 指向已存在空目录；`-- --evidence=<回执路径>` 保存观察。无生产、主分支、v0.0 或发行变更。


### 2026-11-29 · 训练场任务：取物资、开闸、撤离并重新部署
- 固定 `dedb835` 的 270 项运行输入和一项旧测试依赖。隔离空档从真实大厅进训练场，正常 WASD 走楼梯取到高台第二箱；两个物资箱、电池、控制台的合成 E 均验证长按中断归零，新按住各只提交一次。实际闸门抬起后步行穿过，无传送、没有改任务或存档状态。
- 同一局第一次在撤离区计到 23.75%，走出时归零且不完成；回到区域实际停满 4 秒，只触发一次撤离成功。普通 Enter 重新部署，回出生点且物资、电池、闸门和撤离状态重置，不写战役进度。
- Godot 4.6.3 云 Linux X11/Compatibility/llvmpipe 1280×720 实际画面，50/50；独立无窗 45/45（同一序列，窗口多五项原图）。窗口按需渲染五个真实游戏状态：穿门、倒计时、离开、成功、重新部署；帧间未录，不是连续录像。截图对照 SHA-256 `5fad03d85f45937d3636d1a20bb251574766addd08727d9d3e563cda003cece9`，窗口回执 `15c13b775565828cfeb96d5e4c487f1b0b4f2393afad95618e55f6d52c9ae25e`，无窗口 `05920c8a43e9fbb52c72022ce0cf462d9e779fdef84064e548bc4c42df97bd6a`。浅墙前成功文字对比有限，不把这张图当全面 UI 可读性验收。
- 可选 `tools/campaign/qa_training_extraction.gd` 使用隔离 HOME/XDG、`ARC_TRAIN_EXTRACT_ISOLATED=1`、固定 60 步，窗口可用 `ARC_TRAIN_EXTRACT_FRAMES` 指向已有空目录。无生产、主分支、v0.0 或发行改动，不代替完整战役或原生平台验收。


### 2026-11-29 · 训练场：浅墙前读清撤离成功与重开按键
- 上一轮实图确认浅墙前「撤离成功」和重开键提示不够清晰。只在训练场成功状态沿用并加清原有字缘，把键盘第二行缩短为「Enter 重新部署」并略增字号，手柄原菜单路径保留。不新增面板、装饰线或阴影层，不移动文字锚点、不改其他 HUD、任务、存档和按键。
- 固定 `6168c37` 的 270 项运行输入和两个旧复验脚本；正常取两箱、取电池、开闸、失效重进、站满四秒、Enter 复位。云 Linux Godot 4.6.3 X11/Compatibility/llvmpipe，1280×720、1280×800 每尺寸前/后各 50/50，四份窗口回执逐字节同；独立无窗前/后各 45/45 且回执相同，均无战役存档写入。
- 两个尺寸同镜位，差异只在成功字块 `(538,161)–(677,207)`（800p 下移 40px）；进入、倒计时、取消、重新部署四张均逐像素相同。实图对比 SHA-256 `8dc7be7e90dd92647415b80c066e398b125e6c6c7a1e6b58d9039838f38e4c55`。只验证该键盘路线/两个尺寸，不代表全部背景、手柄实体输入或原生验收；无发行改动。


### 2026-11-29 · 发行准备：两条打包命令共用同一份材料清单
- 原 `desktop_notices.py` 会接受只有 20 项说明的归档，另一条命令需要 22 项。保留两条命令的现有参数，统一由 `check_distribution_notices.py` 生成和按字节核对同一份清单；旧打包入口不再漏掉 Wenrexa 来源与参考说明。两种官方 Godot 通知文件命名仍各按原入口使用，并核对 4.6.3 固定 Git blob。
- 云 Linux 固定 `f4c81be` 的 22 个 ARC 输入及 2 个官方许可文件，旧命令确认放行 20 项测试归档；新两入口均产出相同的 22 项，既有 20 项字节不变。两入口均验过正常归档，并分别拒绝两份新增说明缺失或单字节变更的归档。旧打包入口仍拒绝覆盖已存在目录及不匹配的 Godot 许可。本轮 16 个命令核对（含旧版对照和预期拒绝）通过；测试 ZIP 不含可执行文件，不是新包、版权重新授权、签名或 Windows/macOS 原生验收。不改游戏、主分支或现有发行。




### 2026-11-29 · 训练场撤离后用手柄重新部署
- 精确 `222ff06` 的 270 项运行输入、原撤离夹具和两个溯源检查脚本，共核 273 项。独立空档正常大厅 → 训练场 → 取物资、电池、开闸 → 中断并重新完成撤离。路线照旧使用合成键鼠；新增手柄段走原输入：Start 进暂停默认「继续行动」，方向键下移一格选中「重新部署」，B 关闭且不重开；重新打开后按 A 确认回出生点，按住确认没误触发起跳。
- Godot 4.6.3 云 Linux X11/Compatibility/llvmpipe 1280×720，56/56；独立无窗口手柄分支 50/50，Enter 旧分支 45/45。重置物资、电池、闸门与撤离进度，未写战役档。两张实际游戏图为暂停高亮及重开一刻，不是连续录像；图 SHA-256 `b4fae1548a8a46228015938c5c3c232d1eb1412629b2e16f406d41e099bac5b3`，窗口回执 `5702bedc02fcf607b99db87777a040c0bb11b7a4a3150c7351276e9dfd195fce`。
- 在原 `qa_training_extraction.gd` 另选 `--mode=training-pad`，默认 Enter 测试不变。此次无生产/UI、实体手柄或原生发布验收变更。


### 2026-11-29 · 大厅手柄：选角色、取消加载、再次进入
- 精确核对 `c94d319` 的 270 条运行文件与 4 个原测试脚本。隔离空档从原大厅用合成手柄方向键选机械骨骼，A 保存选择。A 开始真实异步加载，B 在进入前取消；「开始训练」恢复焦点，旧请求未进入场景、未开战役出击。
- 同一次游戏进程再次进入训练，按 Start 打开暂停，再用方向键和 A 返回大厅。角色和出发按钮焦点保留，重新入场角色正确。记录前 20 个物理步并复验：冷启动按住 A 进场未误跳；回大厅后已注册的 A 走原按钮松开确认，也未误跳。窗口和无窗口主、备档各自逐字节相同，均无战役回执和活动出击。
- Godot 4.6.3 云 Linux X11/OpenGL Compatibility/llvmpipe 1280×720，22/22；独立无窗 20/20。实际两张原图：取消后大厅 `a6777e33beb61580bbd84204c000e6b8618d20d9c403e55f109b3cb1098fdc66`、重新入场 `122397e4a17b6264d1825314a27bf0cd12d9583b83f4372fbf3525b5e3294b26`。可选夹具 `tools/campaign/qa_front_pad.gd` 仅用隔离空档；窗口设 `ARC_FRONT_PAD_FRAMES` 指定新帧目录。没有改生产、UI、发行包，未测实体手柄或完整战役。


### 2026-11-29 · 发行前：一起核对 Windows/macOS 下载包
- 原归档校验是单平台，材料说明原来另起命令。现在 `verify_release_archive_identity.py` 可从同一冻结构建记录核两平台：原单包参数照旧，另加 `--peer <另一平台 ZIP> --peer-zip-sha256 <另一平台 ZIP SHA-256> --project <构建使用的精确源码目录> --godot-notices <固定的 Godot-*.txt 目录>`。两包各核自身 ZIP 哈希，共用同一个提交标识及 PCK 预期哈希，在各自同一个打开的归档中逐字节核对 22 项声明。任何一包不符都不输出通过回执，并标明出错平台；原单包、独立声明校验入口保留。源提交标识仍由受信的构建记录提供，不由这个脚本推断。
- 云端 Linux 从 `fb05b2f` 核 22 个 ARC 输入及固定 Godot 官方的两份原文，测试容器装已有真实历史 PCK（不含可执行文件），17 次命令验证通过。Windows 先或 macOS 先的成对结果相同；错下载哈希、把另一份有效历史 PCK 放入该组合、缺说明或改说明、同一文件充两包及不全的参数均拒绝；旧单包与单独说明验证仍有效。仅发行准备，不是当前可玩包、源证明、签名公证或 Windows/macOS 原生验收，未运行 CI 或发布。


### 2026-11-30 · 导出资源包实际通关：仓库首通并在新进程读回
- 固定 `229bb30` 的 275 项运行、导出与原 QA 输入，用官方 Godot 4.6.3 的 Linux 预设实际导出独立资源包，66,432,956 B，SHA-256 `9d1466496cc9bf943b5163abca6ef4b90732fde50aad7ef5f6be1ed95bd190d1`。用原引擎 `--main-pack` 从空工作目录跑，三个外置测试脚本仅把两条 QA 依赖换为绝对路径，包内不放测试或源码副本。
- 从实际赚得的三关档复制独立测试档。正常大厅部署仓库，合成键鼠走到真闸门，确认锁门碰撞，正常供电等闸抬起，通过后提交调度、到北口驻留、结算和返回。只付一份调度清单，解锁泄洪渠。源工程无窗与独立资源包无窗均 35/35；同包真实云 Linux X11/OpenGL Compatibility/llvmpipe 1280×800 按需画面 41/41。三个环境各用新进程原菜单读回 3/3，主备档分别逐字节同。结算原图 SHA-256 `8a49dc4409144918127cccaea15fd77c0096478dcc8a92da3d3cabcad1a86856`，不是连续录像或听审。
- 新增 `tools/campaign/run_detached_depot_smoke.sh`：给固定官方 Linux Godot、可信 PCK、预期 SHA-256、实得三关的主备档目录、全新输出目录。默认无窗；授权云桌面可设 `ARC_DEPOT_SCREEN=x11`。复跑脚本 35+3 项及新旧主备只读校验通过；错误资源哈希和已有输出目录均拒绝。本次不改游戏、主分支、v0.0 或发布包，未测试 Windows/macOS 原生可执行文件。


### 2026-11-30 · 导出资源包连打后半战役：仓库 → 泄洪渠 → 山脊
- 从 `2ee99d4` 的 284 项确切输入建了干净副本，用官方 Godot 4.6.3 从 Linux 预设导出独立资源包，306 项、66,421,596 B，SHA-256 `4dc5cfd21bc8ffdfe19fc8bd78458b41dd7695749f1ae05a0a03456848fbeaee`。导出清单无 `tests/` 或 `tools/`；从空工作目录以 `--main-pack` 运行，仅把 13 项测试依赖置于包外，不读生产源码。使用实际挣得的前三关档副本，未造奖励。
- 合成输入正常部署仓库、开闸撤离、点「下一关」，西桥通过泄洪渠再点「下一关」，山脊两波防守后撤离。两次都有原过渡淡入淡出状态且镜头已就位，中途不回大厅。最终只发各关一次，保留原三个回执；新进程原菜单显示主线 6/6 且开放支线。云 Linux 无窗资源包与源工程各 99/99、重开 5/5，前后主备分别相同；山脊 10 次扣弹匹配引擎声音事件计数，未录制或听审。
- 在 `run_detached_depot_smoke.sh` 加可选 `ARC_DETACHED_ROUTE=late`；默认仓库路径回归 35+3，拒绝未知路线和给该无窗路径传 X11 模式。只是相同导出资源的后半实测，不是六关从空档连续录像、硬件性能、Windows/macOS 原生或发行验收，未改生产、主分支和旧发行。


### 2026-11-30 · 导出资源包从空档完成六关，并在新进程读回
- 核对 `240ab9e` 的 284 项运行、导出和原 QA 输入。官方 Godot 4.6.3 Linux 预设从干净副本导出资源包，66,421,548 B，SHA-256 `0cb05e8c4160d07729e3eb1e63ef83aa0c2cb9fec39be06e910a959b5ee9b06f`。独立读目录与 306 项内容哈希，无测试、工具目录；从空工作目录用 `--main-pack` 启动，11 个测试依赖置于包外。
- 真空档不复制种子。使用合成输入经游戏大厅、六关实际目标和撤离结算，在一个进程完成六场出击，测试路线允许按原菜单切关，不等于连续转场录像。六份唯一成功回执、六份各一次奖励，不留活动出击。无窗 224/224，另进程原菜单 5/5，显示主线 6/6 和支线；主备档分别逐字节不变。主档 SHA-256 `0fc84d022b7ba1d80ec1c23f52b2479b62a5c05fcca71e740c58acda6f8dc0a2`，备档 `ee67a647c0c38b7c21f4e4819f89c2b245955ac39512fdbf46842575abbf2125`。
- 现有 `run_detached_depot_smoke.sh` 新增 `ARC_DETACHED_ROUTE=six`，第 4 个参数传 `-`。拒绝带档跑空档模式或给该模式传 X11，正常参数仍需精确引擎与包哈希。此次不改游戏、主分支、v0.0，不是实画全片或 Windows/macOS 原生运行，也不发布。


### 2026-11-30 · 训练场的物资与常规装备改为单按拾取
- 固定 `368b173` 的运行输入。原正常大厅进训练并步行到第一箱，合成 E 短按无拾取；修后统一用新按下拾取两箱、电池、训练步枪和护甲，不改背包、消耗、箱盖、碰撞或离场。按住时跨目标不连捡。供电柜保留 1.25 秒长按（松开清零），有贴手动画的近战武器暂保原长按与接触判定。
- 云 Linux Godot 4.6.3 X11/OpenGL Compatibility/llvmpipe 1280×720，原问题 7 项仅目标失败，修后普通合成键鼠 45/45 含上楼取物、供电、撤离取消/重试和 Enter 重开。无窗键鼠 39/39、合成手柄 X/重开 44/44、场景 27/27、训练步枪与库存 29/29、重开释放闩 13/13；背挂步枪下原贴手拾剑测试 180 采样通过。未写战役存档，未验实体手柄。
- 原/新提示同机位实图，其余像素逐一相同；变化只在 `(621,409)–(661,421)` 原提示文字，未增控件或改布局。全尺寸上下对照 SHA-256 `8960aea1299bb27bd57ec135a0d88de457c0bedaca1708e82fddf23cae7d21fe`。非全程录像或平台验收，不动 main、v0.0 或发行包。


### 2026-11-30 · 训练场近战拾取：单按后仍需手部接触
- 基于 `98c137a` 的 276 项精确运行与 QA 输入。原实际 E 短按在松手时取消触碰动作；现在短按触发原伸手、接触和提起，松手不取消，但移动离开、接触不成立、打开背包或暂停仍取消。每件物品只在实际接触后入包；供电柜仍长按且松开清零，常规拾取不变。不改动画、物品或 UI 布局。
- 实际训练场合成按键、夹具摆位，松键后仍见伸手且未先入包，接触后只进包一次。云 Linux Godot 4.6.3 X11/OpenGL Compatibility/llvmpipe 1280×720，窗口 5/5，三张真实游戏检查点图（不是录像）；无窗口原短按 0/2、修后 2/2，四种近战/盾与接触、取消和拾取回滚 393/393，换持与盾 12/12、背挂附着 180 样本、正常训练整条路线 39/39。三图 SHA-256 `73bb009667d74ec458c189c0dd3d5bb08331c693af1f5dcf6b70b83e5ac695fd`。不作实体手柄、正式发布或全程录像验收。


### 2026-11-30 · 连续转场中失焦：保留暂停直到玩家继续
- 基于 `ddb106c` 的 274 项精确运行与 QA 输入。从实际前三关档出发，经仓库供电、调度、撤离并结算，点击现有「下一关」。在旧结算尚未切换的淡出阶段模拟引擎窗口失焦信号：原代码丢失该信号，泄洪渠场景进场后开始运行；修后复用原暂停菜单，点击「继续行动」才恢复。不改布局、画风、摇杆或存档玩法。无失焦对照仍自动进入下一关。
- 云 Linux Godot 4.6.3 X11/OpenGL Compatibility/llvmpipe 1280×800：原 41 项仅目标失败，修后 45/45；独立无窗修后 40/40、无失焦对照 36/36。暂停中移动无效，继续后新按有效。首通调度清单只发一次；两次均绑定同一泄洪渠出击，云端窗口与无窗最终主备档分别逐字节相同。实图上下对照 SHA-256 `f024e23849188394a25d1baf504e23b7b2231d99c1c66d4aeeb6e025dfcb0303`。仅信号模拟与真实渲染，不冒称操作系统 Alt-Tab、原生平台或全片验收；未改发行。


### 2026-11-30 · 松林云录制限时诊断：阴影是开销之一，不采用关阴影
- 固定 `1b21f73` 的 271 项运行及 QA 输入，Godot 4.6.3 云 Linux X11/OpenGL Compatibility/llvmpipe，1280×720。真实空档原菜单进入松林，合成输入；只诊断用同机位暂停，从原生视口逐帧强制绘制并读回，按开/关/关/开四批各四帧，切换首帧单列预热。16 张有效绘制、合计 24/24；六次稳态样本各组中位数原 7.482 秒/次、关太阳阴影 3.336 秒/次。计时包含读回，不是实时 FPS 或目标硬件数据。
- 关阴影使地表、树间及角色失去明显阴影，真实像素不等价，且单次仍超过三秒，不移除正式阴影，不重试同一渲染路径的长片。同场恢复后关键帧逐字节同原始 PNG（SHA-256 `25d7574938978f7b4ecb81704ce0fbc8be1762f7d77d11775947b4ee9be54589`），计时 JSON `5f06d9acd6f6f680ed7c531b84af78793cc1adc351ae6f95ac292864e5a51d46`。探针仅在隔离空档真实云桌面用，未改生产、档案玩法、主分支及发行。完整战役渲染和 Windows/macOS 原生验收仍未完成。


### 2026-12-02 · GitHub Pages 三关试玩已发布
- 试玩：https://jame100101.github.io/arc/ 。游戏源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`；Pages 提交 `1e1ca45f11abc8d070b966099bd397897f93a7d7`。构建与复验后推送 46957704008；GitHub Pages 部署 46958935432 成功。main、v0.0 不变。
- 正式 Godot 4.6.3 单线程 Web 包，220 项已核，限训练场、仓库、泄洪渠，不含松林、山脊或诊断探针。云 Chrome 软件 WebGL 经正常浏览器键鼠操作完成仓库供电、开门、调度、撤离，按下一关，实际看到泄洪渠入口后立即刷新，仓库成功回执和唯一奖励保留；同源旧版角色档迁移及双标签保存保护通过。
- 云浏览器打开线上地址并看到实画菜单；独立从线上下载核对 HTML、PCK、WASM，和验收包 SHA-256 一致。线上 PCK SHA-256 `9f365167aa3105429ff3dce37db5219e8701191f56505b9727ecfd5e4d046350`。整条路线是在同一包上线前验收，不称线上全关、全战役、实体设备或 Windows/macOS 原生发行验收。


### 2026-12-03 · 桌面候选归档与原生无窗口启动
- 固定游戏源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`、Godot 4.6.3。云 Linux 归档任务 46993901117 检查 Windows x64 PE、macOS arm64/x86_64 通用 Mach-O、ZIP CRC，以及两包各 22 项许可文件。共享 PCK 为 66,442,368 B，SHA-256 `a2c46656b63fd6b989c206f3e9b321781432918fbd357333e96f5bcabff5fcf9`；从包独立提取的 PCK 通过 Linux 无窗口启动检查。此任务未上传 ZIP。
- 云端原生任务 47000255850 在 Windows Server 2022 AMD64 与 macOS 15.8.2 arm64 分别重新导出，实际运行各自的桌面应用无窗口入口，按 180 帧退出，退出码 0，运行日志无 ERROR；macOS 本地 codesign 核验通过，并非公证或下载后的 Gatekeeper 验收。Windows PCK SHA-256 `a0b4a12b4e508259a456a15f7cc69eb4f6d40e5e4ed5e0f1e7e9bd8d03ef0cb2`，macOS `7480277b2604ddd77fc8a5d34ee1d3772e25f6d6c93aa35f745bc419aa31885c`。三种 PCK 字节不同，不能把本次运行与上述归档或将来下载包合并成一次验收。
- 下一门槛是冻结、保留同一候选 ZIP 对，核对 ZIP 和内含 PCK 后，在相应云端系统用正常入口、画面和输入验证安装、出击与结算。仍未验证原生图形游玩、Intel Mac 执行、最终下载与签名限制，不发布桌面完整版。GitHub Pages 与既有版本不变。

### 2026-12-03 · Windows 与 macOS 云端启动画面
- 在 `1c509efaeb5ee0a57d2c9a60072034dd4dd392c0` 增加不上传文件的原生图形检查。构建仍固定游戏 `6b51edaaf7af4eccdbb488e298fa3a526af02b06` 和官方 Godot 4.6.3。云端任务 47008726219 两平台成功；用各平台真正导出的进程、独立安装目录，普通入口以引擎固定步长录制，各实际写出 120 张 1920×1080 PNG，图形进程正常退出（Windows 27.89s、macOS 39.57s，不是 FPS）。各对三张后段图解压、检查 PNG CRC 及颜色，Windows 3,972 色、macOS 3,982 色，排除空白/单色输出；各平台后三张帧哈希相同，未由人眼验图。
- Windows Server 2022 AMD64，Compatibility/ANGLE D3D11 Microsoft Basic Render Driver，PCK `dd99ef67ca039bc3887a2026471a84c798ebd31d4aead72d1a222969cd6382db`，抽样 PNG `e68f2cde6535ab147f6a38ffaaa6a0bf066201b38a2fb5554c4a8323a46c8b23`。macOS 15.8.2 arm64，Compatibility/ANGLE Metal Apple Paravirtual device，PCK `3c8ef48b04880b66090a554b2c05184b50ac7834a5f643862e778650d9524ff8`，抽样 PNG `6e2cadcc91acff4c9f3b335e815578eff5c6b306b670988f39db7a04e5f55e95`。
- 仅验证这两套云端原生启动画面路径，不是操作系统实录、玩家输入、完整出击结算、签名公证、硬件性能或最终包验收。PNG 和包仅在临时构建机，没有上传；main、v0.0 与 Pages 未改。下一步用同一批保留的候选包做两平台正常键鼠出击、结算和复开存档，再决定可交付下载包。不得用之前归档的不同哈希资源代替。

### 2026-12-03 · Windows 云端键盘进入训练并打开原界面
- 固定源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`、Godot 4.6.3，从 Windows Server 2022 本机导出，并把两个运行文件装入临时 QA ZIP；CRC 校验、全新解包、相同字节启动，结束后 ZIP 和 PCK 两次哈希一致。运行 `47020384569` / job `143960279346` 成功。QA ZIP SHA-256 `325460f113c87a8564abf3969b5153097ebaf916d10d35d4deb98c8852886ef4`，PCK `3f2e0938fede28a90972275d89e6690e4b7ace7fe96166b0661c552cf023e923`。不是发行完整包、未上传。
- 在原生前台游戏进程使用 Windows 合成键盘输入，确认每次按下/松开实际进入 OS 输入队列。Enter 走原大厅默认训练场入口，日志读到实际场景并捕获鼠标，窗口呈现新画面；Tab 打开背包并释放鼠标，Tab 返回并重新捕获；Escape 打开另一套暂停界面并释放鼠标，正常关闭退出。照片仅在运行机内作采样比较，不上传；不是人手操作或人工审图。先前把场景加载日志或旧画面当闸门导致提前失败；本轮等真正画面更新，没有修游戏代码。Windows 软件 ANGLE/D3D11；用 Dummy 隔离该云机前一次 WASAPI 初始化失败，未验声音。
- 仍需保留发行候选并做相同 ZIP 的实际出击、结算、复开读档与音频，macOS 交互仍待验。不改 main、v0.0、GitHub Pages 或发行产物。


### 2026-12-03 · macOS 云端原生训练与背包
- 源码仍为 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`、Godot 4.6.3。在 Apple Silicon macOS 15.8.2 云机用 ANGLE Metal 虚拟设备，从临时 ZIP 新解包；CRC 与本地签名核验通过。QA ZIP SHA-256 `6451932fd96e4e12949b2d293cb63dadd3552c56f3063a1fb7467669d6e0b56e`，PCK `0ac311d73369f8eacbbe08dd5c8a93045d43b4bcfd4b272b91e84ebe53c00950`，未上传。
- 云任务 `47032517655` / job `144000593730`：Enter 通过原生前台进程进入训练，导出场景日志和窗口画面都变化；第一次 Tab 后窗口实际识别到背包文字，第二次 Tab 后标题消失且实画回到无弹层状态。以实际窗口截图、可见文字及像素差判定，不是人眼审图。Escape 后窗口明显变化，但没有读到暂停文字，检查整体失败，暂停状态和原因未证实，不能当成游戏 Bug 或通过。不继续反复运行同一验收脚手架。
- 未验收手工游玩、最终下载包、下载后 Gatekeeper、正常声音、完整出击结算和重启读档。只动验收工具与进度记录，不动线上试玩、main 或 v0.0。


### 2026-12-03 · Windows 云端松林战役主动撤弃
- 游戏仍固定 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`／Godot 4.6.3。Windows Server 2022 云机全新隔离存档，通过原菜单鼠标选松林、进入 `pine_recovery`，场景日志、前台窗口实画变化、鼠标捕获和活跃记录 `sortie-1` 同时核对。Escape 和原「返回主菜单」正常输入。两次独立运行（`47035321891`、`47038825862`）均在主动关闭进程前完成落盘：唯一撤弃记录、零奖励、无活跃出击、不解锁后续。未用测试写档或游戏状态注入。
- 两次任务整体失败：第一次新进程尚未完成菜单确认便检查，第二次未满足“已加载主菜单且鼠标释放”复合条件。两次均已见重开前台窗口，但未验证重开菜单及读档，不能据此称游戏有存档故障或已通过。后一次 QA ZIP SHA-256 `8224d925c572fe83859ae78f47a5e20f38eb07ecc8d31b51d91825f89477a377`，PCK `dc13f206cd4475c6e50721cd57e2d6554d60155c796285d9503ddd1479cc80e6`；两次各自独立生成、未上传。
- 本轮不算成功撤离、奖励、读档或完整包验收。后续优先补成功路线，再独立验证重开；不重跑不变的撤弃脚本。未改游戏、main、线上试玩或发行。


### 2026-12-03 · Windows 云端松林正常拾取第一件物资
- 固定游戏源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`，Godot 4.6.3，Windows Server 2022 软件 ANGLE，800×500，Dummy 音频。云任务 `47046640478` / job `144047949540` 通过。正常菜单进松林，按实画小地图指引做 Win32 WASD 和 E；两次新截图均见 A 消失、B 留在原图位置，仍是原 `sortie-1`。未写测试存档、未改游戏。
- QA ZIP SHA-256 `94f89fc4936cfb9c41b55042e494f021c6cef22bd90cb8106985a743db2b5fd8`，PCK `c17f362208591f6450ce90a27bf2d831ba05bbdaf53097993ca00a0bd6bdf5ee`，临时包未上传。仅证第一件正常拾取，不代替核对背包、成功撤离、奖励、音质或重开读档。


### 2026-12-03 · Windows 松林同架次三次拾取落盘
- 云端真实 Windows 客户端任务 `47049864873` / job `144058786534`，原游戏 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`／Godot 4.6.3，800×500 软件图形、Dummy 声音。正常 WASD/E，从空档的同一 `sortie-1` 依次拾取物资 A、电池、物资 B，逐项只读核验正式存档 `active.interactions`。没有手改档案、延迟略过或模拟奖励。
- 随后实际采到控制台小地图标记、开始靠近，检测工具丢失标记后停止，尚未操作控制台。整轮未通过；不把找不到标记说成游戏交互故障。供电、撤离、奖励与重开均未达到。QA ZIP SHA-256 `eda223bf15316b105dee8b16c2c384aa34d4c77f4419d1d04df9787081e637af`、PCK `f09ea6109a8a03fed55a2e174790842c72c8fc3ffa4dc21ea7dd99a157fed102`；未上传。

### 2026-12-03 · macOS 云端暂停与继续通过
- 游戏源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`，Godot 4.6.3，验收提交 `de07c71d52d7051e9a886a390c31464aa00faf4a`。GitHub Actions [47072721755 / 144135979335](https://github.com/jame100101/arc/actions/runs/47072721755/job/144135979335) 成功。macOS 15.8.2 arm64 云机，Apple Paravirtual ANGLE Metal，1280×800，Dummy 音频；未用个人设备。
- 原生导出包解包后，以前台游戏进程的 macOS 合成键盘输入实测：Enter 进训练场，Tab 打开及关闭背包，Escape 打开暂停，Return 激活原“继续行动”并回到场景。暂停由原控件区域识别的可见文字和新画面联合确认；继续后确认暂停消失、实画更新。没有修改游戏代码，也不把先前未读出暂停文字当成游戏故障。
- 临时 QA ZIP SHA-256 `42795d507cf21ce9ed532ffdde963ef329bd7ba645df1ac5b82570b16e30166a`，PCK `82ec521bfcecae945589b7fad33e9afd9f482e9a66e37b0372838d861889b299`；仅云机内签名校验、未上传。下载安装后的 Gatekeeper、正常声音、完整出击、结算和重开读档仍未验收。main、v0.0、线上试玩及发行附件不变。

### 2026-12-03 · macOS 云端松林主动放弃已落盘
- Godot 4.6.3，固定游戏源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`；macOS 15.8.2 arm64 云机，Apple Paravirtual ANGLE，Dummy 音频。[验收任务 47095346104](https://github.com/jame100101/arc/actions/runs/47095346104/job/144214711872)。从空档用系统合成键盘走正常菜单、进入松林 `sortie-1`，打开真实暂停，方向键两步选择「返回主菜单」。关闭进程前已核：唯一放弃回执、无奖励、无活跃出击、未解锁后续，且回主菜单画面显示「上次行动：已放弃」。未注入或改写存档。
- 任务整体未通过：同进程菜单已经识别到放弃状态，但通用识别没同时读到「开始」「退出」，未执行正常退出或新进程读档。不能据此称读档通过，也未证明游戏故障。
- 临时 QA ZIP SHA-256 `6fc913f6ee7d5ab6d66232b6fb5cd1025654175227079752ec7b02001f65c8ae`，PCK `8a823ea2d0629e014608cd2405e458d0772372f361c73f668e7e93cf1ce289a8`，均未上传。未验成功撤离和下载包，也未动线上、main、v0.0 或个人设备。

### 2026-12-03 · macOS 云端正常退出后重开，放弃回执回读通过
- [任务 47100814488 / 144233763932](https://github.com/jame100101/arc/actions/runs/47100814488/job/144233763932) 通过。游戏源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`、测试提交 `57f8c46b81b088d448887d947bcfe417d6bb67c9`、Godot 4.6.3，macOS 15.8.2 arm64 云机的隔离档及原生包。
- 正常菜单进松林、正常放弃 `sortie-1`，在关进程前落盘唯一放弃回执、零奖励。实际菜单「退出」正常结束且存档字节不变。用同一份包重开独立进程，实际新菜单显示「上次行动：已放弃」；正常再次部署生成 `sortie-2`，旧回执原样保留、背包无奖励。未改或注入存档。
- 临时 QA ZIP SHA-256 `a30782b948f967d2ca40138feaefaa5b5942a06c62b7782ebc3f2d1b5496e329`，PCK `48d6d9af8e34b46f0db7dcf5ffcd2cf246a0fd57760c303e3ae2cd510701a7d0`，未上传。只验主动放弃及重开，不替代成功撤离、奖励回读、音频、下载后安装或正式双平台版本验收。未改游戏、main、线上、v0.0 或个人设备。


### 2026-12-03 · macOS 云端松林第一件物资落盘
- [任务 47115162415 / 144284066256](https://github.com/jame100101/arc/actions/runs/47115162415/job/144284066256)，游戏源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`／Godot 4.6.3，macOS 15.8.2 arm64 云机。空档正常入口进松林，同一 `sortie-1` 经系统合成 WASD/E 拾取 A。两张新窗口截图均识别到 A 消失、B 仍在；原游戏存档自然记录且只记录 `supply_a`。后续电池接近因小地图标记未能继续，整轮未通过。
- 临时 QA ZIP SHA-256 `d99fae42c59c7b652a8ba03309d92ae09d0428a88ef64d62fb627836e1e6fef2`，PCK SHA-256 `98b0a390275bfdee35f61b866477c68b2e30f028eb9da3060ad427ce6fddc0db`，未上传。后续验证改用短移动及可见 B 标记辅助定位，仍须读取原游戏实际交互记录。该诊断提交 `734876d55cca716c93038c23481b92d3345a2678` 的任务 [47134204594](https://github.com/jame100101/arc/actions/runs/47134204594) 显示作业被取消、无执行步骤或可读日志；未确认原因，也未验证新定位逻辑。未改游戏、main、线上或发行。供电、成功撤离与重开奖励仍待验。

### 2026-12-03 · macOS 云端松林同架次三次拾取落盘
- [任务 47134204594，第 2 次 / job 144437900338](https://github.com/jame100101/arc/actions/runs/47134204594/job/144437900338)，测试提交 `734876d55cca716c93038c23481b92d3345a2678`，游戏源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`。Godot 4.6.3，macOS 15.8.2 arm64 云机。正常菜单进入空档 `sortie-1`，用系统合成 WASD/E 依次拾取物资 A、电池、物资 B；逐项核对原游戏存档，顺序完全一致，未写入测试状态。
- 控制台前第一段移动后，小地图地形配准置信度不足，未按供电键，整轮未通过。不据此判定游戏故障；供电、撤离、结算、重开读档及下载包未验。临时 QA ZIP SHA-256 `3763be3e58635b69821e135a3d43d6c3901919f4ec28650c9455a40fb9debfda`，PCK `d3fb507ecf308094a7ea4015d1b2e1d1e548ae9c0f77a5310aa82bb22862a03b`；未上传或发布，未改游戏。

### 2026-12-03 · 桌面下载包分别锁定 PCK 校验值
- 旧成对校验默认两平台的 PCK 字节相同；同源原生导出的记录已经表明两包可能不同。开发提交 `4683e8266c02a1de8a3017b48fb0b9ad37bd9b28` 支持成对验证时追加 `--peer-pack-sha256 <另一平台 PCK SHA-256>`，须从同一冻结构建记录取两份 ZIP 及各自 PCK 的值，而非从不明来源的下载包自取哈希作为预期值。未提供新参数时仍保留旧的共用哈希模式。两包原有 ZIP、内置 PCK 和材料说明字节门槛不变；两平台分别返回包身份。
- 云端 Python 编译及 7 项合成归档检查通过：旧版误拒不同 PCK、新版两种平台顺序、共用 PCK 向后兼容、错误的对端 PCK/ZIP/说明均拒绝。合成归档没有真实可执行程序。Actions 47201446035 跳过，未产生 CI 实测。此项不验证源身份、签名/公证、下载安装、启动或游戏流程。
- 当前没有可发布的冻结双平台包。macOS 最新实际任务 [47191878878](https://github.com/jame100101/arc/actions/runs/47191878878/job/144559300435) 仍只证同局三次拾取，未识别控制台标记且未按供电键。下一条原生验收需要可核对的私有云画面或另一种独立路径；未改变游戏、主分支、线上或历史发行。

### 2026-12-03 · Windows 云端重开读档并实际再次出击
- [任务 47222638320 / 144668615732](https://github.com/jame100101/arc/actions/runs/47222638320/job/144668615732) 通过，原游戏源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`，测试提交 `e15e3fc7df292bf5e37ee0e8d9f9cffe8b0075a1`。正常菜单进松林并主动放弃 `sortie-1`，自然存档只有一条放弃回执、无奖励；退出后独立重开，实际呈现菜单，存档字节与退出前一致（SHA-256 `2cc1623cba30654dc4e555e00cbee47dde28e2bf14177e6f9b217e34c15bb086`）。
- 新进程从正常菜单再进松林，生成 `sortie-2`，原唯一回执与解锁状态原样保留，背包无奖励。未注入或改写存档。只通过放弃重开与再出击，非成功撤离、正向奖励回读、音频或最终下载包验收。未改游戏或发行，未使用个人设备。

### 2026-12-04 · 桌面包格式预检与松林验收边界
- `5b0132953a441130793a38878bf7b15659a222c8` 为验包工具提交，不改游戏。原 ZIP、PCK、成对版本和材料说明检查保留；另外核 Windows 的同名 x64 PE32+ 程序头，以及 macOS 的 Info.plist 所指程序、Universal Mach-O 表内 Intel/Apple Silicon 两种切片和切片范围。云端 Python 编译及 13 个合成归档样例通过；没有用最终发行包做这项检查，检查不证明能启动、已签名或已公证。
- [macOS 云端任务 47235661720](https://github.com/jame100101/arc/actions/runs/47235661720/job/144713963772)，固定游戏 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`：A 与电池在同局真实落盘，但第二处补给的画面提示未被识别，随后丢失小地图标记并超时。该轮没有第二处拾取或供电，不能认定游戏交互故障，也不覆盖此前三次拾取的正证据。不重跑同一套小地图/文字启发式。下一次成功撤离检查需要不同的可验证云端路径或可审的真实画面。
- 暂未形成通过验收的下载包。两平台成功撤离、结算、完全关闭后重开奖励、下载后安装启动及常规声音均保持待验。未使用个人设备，未改主分支、网页试玩或发行。

### 2026-12-04 · 两份实际桌面导出包通过格式和许可检查
- [任务 47247707269 / 144755108915](https://github.com/jame100101/arc/actions/runs/47247707269/job/144755108915) 通过。验收提交 `60b6cecaaa7363fa6d3730121495884d5c1e059d`，固定游戏 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`，Godot 4.6.3 Linux 云端交叉导出；Windows x64 PE32+、macOS Intel 与 Apple Silicon 通用包、两包各 22 份说明文件均通过，另有 Linux 无窗口菜单烟测。
- Windows ZIP 100775415 B，SHA-256 `cd3001e3f900d4d7f403f20fd47b994412cc3f48a279ce51947428f6af23af7c`；macOS ZIP 127257380 B，SHA-256 `dfdc6c1399bf0fff08303b3d7c1bb6e62eb46fa9ee75a3fa8d04cd0b244b4d77`；该次两包各自实测同一 PCK SHA-256 `70441f1be85989d94ae04ec5fc38cbd0ce14fd4549754cdfe42284099654090c`。没有保留 CI 附件。此前 Windows/macOS 原生玩法日志的 PCK 来自另外的导出，不移植到这两份包。
- 下一步须取得私有暂存的同源候选两包，锁定每包 ZIP 与 PCK SHA-256，并用同一份包实测各自平台安装、启动、成功撤离结算并重开奖励，再核最终下载字节。当前未验这两包的原生启动、签名或公证、完整玩法和正常声音，不发布，不用个人设备。

### 2026-12-04 · Windows 云端源码六关与重开存档通过
- [任务 47266235614 / 144817411187](https://github.com/jame100101/arc/actions/runs/47266235614/job/144817411187) 成功，验收提交 `5bcbb135785ec0b938a03d84e018dbfad6e039c0`，固定游戏源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`、Godot 4.6.3。前次任务 47263081070 在结算后因 Python 输出编码终止；只修 UTF-8，未改游戏或删减断言。
- 单一空档从菜单进入并连续完成六关，五次“下一关”衔接；六条独立撤离回执，六份奖励各发一次，附加行动解锁。末关通过 Return 回到主菜单；独立 Windows 无窗口进程重开后仍显示主线 6/6，主档 SHA-256 `0fc84d022b7ba1d80ec1c23f52b2479b62a5c05fcca71e740c58acda6f8dc0a2`、备份 `ee67a647c0c38b7c21f4e4819f89c2b245955ac39512fdbf46842575abbf2125` 均不变。
- Windows Server 2022、ANGLE D3D11 Microsoft Basic Render Driver、引擎合成输入及 Dummy 音频；11 张 1280×720 检查帧通过尺寸及不同哈希校验，无保留附件、没有视觉人工验收。不是导出包实测，不代替同一候选 Windows/macOS 包下载安装、原生玩法、听审或发布门槛。

### 2026-12-04 · macOS 云端源码六关与存档重开通过
- [任务 47285316913 / 144880476577](https://github.com/jame100101/arc/actions/runs/47285316913/job/144880476577) 通过；验收提交 `b8949fc608faac4978e37a6bf1d091fdaa86c1f4`，固定源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`、Godot 4.6.3。在 GitHub 托管 Apple Silicon macOS 15.8.2、ANGLE Metal 虚拟渲染设备，用引擎合成输入从空档连续通关六关，174 项游戏检查与独立无窗口进程重开 5 项检查无失败。六种奖励各发一次、附加行动解锁、结算按钮正常回菜单。11 张实际 1280×656 画面尺寸和唯一哈希通过，无保留附件或人工审片。
- 与上一条 Windows 实测源提交相同，主档及备份的 SHA-256 分别在两系统完全一致，各自重开后均不变。前两次 macOS 外层校验因云机实际窗口尺寸不等于请求值而未执行重开；本次按实际视口和逐张 PNG 尺寸记证，不改游戏。Dummy 音频，不等同于下载包安装、首次打开、普通设备实操、听审或发行。下一步需对同一对私有暂存候选包逐一验证；macOS 须用最终分发 ZIP 做正常下载、解压、首次打开并核对哈希，不绕过系统检查。

### 2026-12-04 · macOS 分发检查拒绝临时签名包
- [云端任务 47294364406 / 144910175611](https://github.com/jame100101/arc/actions/runs/47294364406/job/144910175611)，固定游戏 `6b51edaaf7af4eccdbb488e298fa3a526af02b06`，Apple Silicon macOS 15.8.2。临时导出 ZIP 127183596 B，SHA-256 `66ea0c7dedb87223c23ed743f62dd924ad4dd26c538663187f69591521248679`，PCK SHA-256 `f188a43765c191a3d19282ee1246f8fcf0ef4aab3ac41aadb3e3615787ec58c9`。系统本地签名校验成功，但签名为 ad-hoc、无 Team ID；Gatekeeper 评估拒绝（3），无嵌入公证票据（65），分发检查另报 Internal Xprotect Error（70，未给出具名检测或原因）。CI 绿表示成功收集诊断，不是分发通过。不是之前交叉导出候选对的同一字节，也未进行浏览器下载或首次打开。
- 不绕过系统检查、不发布。已加同机官方 Godot 对照，尚待结论。正式候选仍需核实 Developer ID/公证渠道以及确切下载包首次打开。Windows 验收链独立推进。

### 2026-12-04 · macOS 同机分发对照
- [任务 47297220759 / 144919625628](https://github.com/jame100101/arc/actions/runs/47297220759/job/144919625628) 在相同的 Apple Silicon macOS 15.8.2 云端进程环境内：原厂已公证 Godot 4.6.3 对照通过本地签名、Gatekeeper、分发检查和票据验证。该次 ARC 临时导出本地签名完整，但再次被 Gatekeeper 拒绝；仍无票据，仍有未定位 Internal Xprotect Error。排除该次云机对所有应用都拒绝，未确定此错误成因或签名后会消失。
- 对照实际 ARC ZIP 127183590 B SHA-256 `90eabc5c3c8a7f9cbb9fd42f62707cd12ac51769d0d63d27bb635ac480d469a4`，PCK `67df2eb96b4642544c41563d4eb7da4ea090ed797d1868ae5fc28c5588e5db01`，不同于此前临时候选，未保留下载附件。在 App Store 以外正常分发需要签名和公证渠道；仓库现有发布流程未确认拥有 ARC 的 Developer ID 或公证接入。未绕过系统检查，不发布。正式包分发签名完成后再以最终 SHA 逐项复验。

### 2026-12-04 · Windows 临时导出签名诊断
- [任务 47312421528 / 144970860931](https://github.com/jame100101/arc/actions/runs/47312421528/job/144970860931)，验收提交 `f4952db2d9c84ae235a3844ac3b46d6c456c0899`，固定游戏 `6b51edaaf7af4eccdbb488e298fa3a526af02b06` 与 Godot 4.6.3。Windows Server 2022 AMD64，从临时 ZIP 解包后，ARC.exe 的 Authenticode 状态为 NotSigned；同机官方 Godot 控制台程序签名 Valid 且有时间戳。PowerShell 状态文案不代表游戏被启动或被拦截。
- 该两文件诊断 ZIP 103042925 B，SHA-256 `b54498f1e05bd500787229c2d2a4c7e1dbc741435e440428ca3d979dd0a0b85e`；EXE `91724f15024a3a545e28ccd83134403d31ce2323a38e51c95e4dfa282f732ab6`，PCK `9e70f0291b79b1ed6cc8573f4aa2425e679318f1b9f6a954c77710c1ca7174f1`；检查前后各自不变。无保留附件，未测浏览器下载、SmartScreen/Smart App Control、原生启动或游玩，不替代正式包含许可的候选包。仍须以最终分发 ZIP 实测首次打开、出击结算和完全退出后重开。

### 2026-12-04 · 专用云机保留一对精确桌面候选 ZIP
- 从固定源码 `6b51edaaf7af4eccdbb488e298fa3a526af02b06` 重建专用云机工作副本，1159 个 Git 文件的字节、Git blob 哈希和文件权限独立核验；导入、两平台导出后再核相同 1159 个跟踪 blob 未变。Godot 4.6.3 stable，官方桌面模板 SHA-256 `3fbe2c0e2dec9d537ab9ec97bcf8da91dcf23357fc51f67092dd068d839290a8`。
- 两份 ZIP 现已在专用云机私下保留。Windows x64 100775580 B，SHA-256 `cffe513d094df62f27f3ef7c84580ea7df094a88f39d20d87ea69eb68f84c40f`；macOS Universal 127257545 B，SHA-256 `129fea0f248f8af400cba60d7aa970d929910bc6b610d98bc02af93ef8193f3f`。该次两包各自实际 PCK 66442384 B、SHA-256 `9ec9e14a47ce1fbc0f7e5d69642738dd70a71d6207241bef2f410dfbb2fead12`，每包 22 份精确说明。严格校验 ZIP、内部版本、可执行文件格式和说明内容；共享 PCK 另用 Linux 无窗口独立菜单烟测，零错误。不是旧 CI 消耗即丢弃的包。
- 此对未上传发行箱或公开，不把其他哈希的原生/分发诊断转记为此对通过。下一步用保持私密的渠道将确切候选转给云端 Windows/macOS 验；macOS 分发签名、公证及最终 ZIP 重新冻结、正常首次打开仍开放。无个人设备、无正式发布。

- 保留的同一对 ZIP 内的可执行签名结构已独立检查：Windows PE32+ 证书表偏移与长度均为 0（没有嵌入式 Authenticode 签名）；macOS x86_64、arm64 两切片都有 CodeDirectory，均为 ad-hoc，且无嵌入 CMS 签名内容。依据 [Microsoft PE 格式](https://learn.microsoft.com/en-us/windows/win32/debug/pe-format) 与 [Apple Code Signing 结构](https://developer.apple.com/documentation/technotes/tn3126-inside-code-signing-hashes)。重新读取 ZIP SHA 与上一条完全相同。这是云端静态读取，不是系统放行、运行、听审、下载或公证验证；不把其他包上的 Gatekeeper/Authenticode 诊断混用，不提前发布。

### 2026-12-04 · 当前双平台候选共用 PCK 的完整战役与恢复回归
- Linux 云机 Godot 4.6.3 无窗口，直接挂载两份已保留的候选 ZIP 内完全相同的 PCK `9ec9e14a47ce1fbc0f7e5d69642738dd70a71d6207241bef2f410dfbb2fead12`。独立工作目录只增加 12 个与固定源码 `6b51eda` 一致的外置测试脚本，不装载游戏源码，不重导出。测试前后核对两份 ZIP 及 PCK SHA-256 未变。
- 从空档由正式菜单进入，五次“下一关”无返回菜单，按实际关卡逻辑结束六次撤离，六份奖励各一次，最终可选支线解锁。主流程 162 检查通过；关闭后独立重开 5 检查通过，主档 SHA-256 `0fc84d022b7ba1d80ec1c23f52b2479b62a5c05fcca71e740c58acda6f8dc0a2` 不变，最终主档和备份哈希均与此前两系统源码验收一致。
- 隔离空档在首关结算后人为阻断下一关存档，33 检查通过：按“下一关”实际进入恢复页，旧奖励与已结算记录保留；撤除阻断后从菜单正常再进第二关，不重复发奖。三段均零失败与零错误日志。
- 这次只补当前候选游戏数据在云机的逻辑证据，使用引擎合成输入，不代表 Windows/macOS 原生可执行、安装、画面、听审或签名公证通过。没有动游戏、线上试玩、主分支或发行，也未使用个人设备。仍待在私密云端原生环境测试最终分发包。

### 2026-12-04 · 当前候选支线与方向键回归
- 候选 ZIP 和 PCK 身份不变，4.6.3 Linux 云机无窗口。旧支线测试误以为 Start 向上直接到机械角色，现行紧凑菜单实际先到人类、再向左到机械。保留失败日志；只纠正测试 `6213fa44d1f4fe788d8c3fddddbf042eb7efb4e1`，用实际方向键遍历可见焦点，不改游戏、UI 或包。
- 从上一轮自然通关档的隔离副本，方向键及 A 按键经正式菜单选支线；局内用引擎合成键鼠及原测试瞄准辅助完成撤离，`sortie-7` 唯一支线奖励，六条原回执不变。结算时 B 不误关闭、A 回菜单焦点回到 Start；48 检查通过，另独立重开 3 检查通过，从未改写原六关证据档。
- 同 PCK 的训练场暂停设置 19 检查通过，重开 11 检查通过：方向键能调镜头距离，2.8→3.1，反转与鼠标灵敏度重开可读。背包 720p 无窗口逻辑 27 检查通过，含空格位默认焦点、明确确认收枪、返回后弹量/归属和存档不变。没有实体手柄、实画、原生下载或安装验收。云机图形会话未能启动，本轮不报新截图或实机。

### 2026-12-04 · 当前候选从旧五关档自然失败、再出击及重开
- 同一候选共用 PCK `9ec9e14a47ce1fbc0f7e5d69642738dd70a71d6207241bef2f410dfbb2fead12`，Linux 云机 Godot 4.6.3 无窗口。只复制此前从真实关卡流程生成的五关档（主档 `ee8de08b2d2dec1ffe737806a0e15abcf9164df3b1af88e2276c44196289b449`）到隔离目录，由正式菜单进第六关，不生成或注入游戏存档。
- 第一局被原关卡敌人自然击倒，无伤害或存档故障注入，`sortie-6` 保存失败回执且不发奖励；回菜单同一进程正常再出击，`sortie-7` 守完并成功撤离，首次奖励只发一份，原五条回执逐项不变。64 检查通过，独立退出重开另有 3 检查通过。最后主档和备份在重开前后 SHA-256 不变，两份 ZIP 与 PCK 哈希不变。
- 仅游戏数据的云端无窗口验证，包含合成键鼠与既有测试瞄准辅助，不是原生下载、手工游玩、画面或听审。未重打包、未修改游戏、未发布。

### 2026-12-04 · 当前候选 PCK 的双肩游戏混音证据
- 保留候选共用 PCK `9ec9e14a47ce1fbc0f7e5d69642738dd70a71d6207241bef2f410dfbb2fead12`，Linux 云机 Godot 4.6.3 无窗口，以新增的外置测试 `5a7964187820478fd3a75ad3d70f54ab1c1d148b` 在 Master 总线实取左右声道 PCM。旧五关自然档的隔离副本；由原菜单进 Ridge，正常拾取装备，合成按键完成右肩开火、Q 换肩、左肩开火，保持同地位。25 项通过，弹量 24→23→22，两个游戏播放计数与独立信号段一一对应。
- 两段均为 44.1 kHz、49,152 双声道音频帧，开火前静音，录制无缓冲丢帧，两声道非零、峰值约 −15 至 −17 dBFS、未削波。右肩左声道 RMS 高约 1.00 dB；左肩右声道高约 1.77 dB，证实本段换肩后混音声像翻转。录音使用 Dummy 驱动；采样和输入不共用时钟，不把偏移解释成延迟，也不代表真人听感、全场音频或 Windows/macOS 输出验收。录像、画面、双端原生下载和游玩仍开放。
- 仅测试/文档。两候选 ZIP 和游戏数据哈希不变，未发布，无个人设备。复用时从隔离的真实五关档用 `--headless --max-fps 60 --main-pack PATH --script res://tests/qa_packed_shoulder_pcm.gd -- --evidence=/ABS/OUT/audio.json`，勿用固定帧推进代替实时时钟。

### 2026-12-04 · 当前候选 PCK 四尺寸 UI 控件检查
- Linux 云机 Godot 4.6.3 无窗口，直接运行两份候选 ZIP 共用的未修改 PCK `9ec9e14a47ce1fbc0f7e5d69642738dd70a71d6207241bef2f410dfbb2fead12`。在旧五关档的隔离副本，原大厅的角色、任务、翻页及开始控件在 1280×720、1280×800、1920×1080、2560×1440 均在视口内且互不重叠。按实际主题字体和内边距测所选按钮文字，最窄的是翻页符，设计坐标仅余 1 px；不据此宣称像素验收。
- 从大厅实际点击进入训练场，四尺寸下均用原 Esc、Tab 打开/退出暂停设置与背包。三个镜头设置控件及主手、副手、胸甲格位按实际矩形测量，未见超边和同组重叠。42 项通过，零错误日志。可复现夹具 `tests/qa_packed_ui_geometry.gd`，测试提交 `e29538a4ee4cefeeec132a9d32b0fec4fdfadc5f`。
- 没有渲染截图，结果不涵盖色彩、边缘、玻璃材质、所有文案、原生 DPI、全屏、目标设备或帧率，不能代替视觉验收。候选 ZIP 与 PCK 哈希不变，没有游戏或发行修改。

### 2026-12-04 · 保留的双平台候选实包未包含七张旧 UI 参考图
- 不重打包，逐件核对保留的 `6b51eda` Windows 与 macOS ZIP（同原 SHA-256，完整 CRC 无错）。分别检查 26 和 36 个归档路径，未发现七张旧参考图或以原文件名命名的导入残留。分别从 ZIP 条目读取 PCK 并计算 SHA-256，均为 `9ec9e14a47ce1fbc0f7e5d69642738dd70a71d6207241bef2f410dfbb2fead12`。
- 云 Linux 官方 Godot 4.6.3 从无游戏源码的工作目录挂载同一 PCK，十项运行资源正常加载；七张参考图及其映射/缓存均未出现，五个开发目录无内容，零失败。回执 SHA-256 `99a7b078f3450d7d6d7a6e8e934307b4562799c39d60799fd36c5fbe8eaea850`。
- `241d3cd` 更正的是开发分支内的说明。原 ZIP 内的通知字节保留原始构建状态，不把单独的文档更正写进原 ZIP，不把素材排除视作全素材版权结论、签名、原生安装或发布验收。未使用个人设备、未发布。
