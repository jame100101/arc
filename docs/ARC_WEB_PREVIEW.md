# ARC 网页验收版

Godot 4.6.3 Compatibility / WebGL 2.0，单线程，不需要 COOP/COEP。
网页先开放训练场与货运站。货运站正常撤离、结算后解锁泄洪渠。
使用浏览器独立的 `arc_web_preview_v1.json`，不导入正式进度或捏造前置关卡结算。

## 生成与运行

用官方 Godot 4.6.3 和单线程 Web release 模板。发布用下面的打包工具，不直接导出私有工程的预设：

```sh
python3 tools/campaign/prepare_web_preview.py --source . \
  --godot /path/to/Godot --godot-notices /path/to/official-notices \
  --output /path/to/staging
python3 -m http.server 8000 --bind 127.0.0.1 --directory /path/to/staging
```

`official-notices` 提供同版本官方 `LICENSE.txt` 和 `COPYRIGHT.txt`。
打开 `http://127.0.0.1:8000/`。用 Chrome/Edge 验收加载、鼠标、Tab 背包、存档重开、声音和转场，再部署静态产物。
不要提交模板、PCK、WASM、存档或抓取参考图到开发分支。浏览器验收不代替 Windows/macOS 安装或实际游玩。

## 公开前

保持当前源仓库私有。Pages 只上传核准公开的输出，不上传整个源仓库。
打包工具在临时副本导入，只保留训练场、货运站、泄洪渠、菜单与共用角色场景。
松林与山脊场景、预览缩略图、独有地形和敌人文件都不进包；两张关卡共用的岩石贴图保留。
它按 PCK 目录和逐项完整性查验场景白名单，拒绝旧宽包、预览原图及测试探针。保留 22 项声明。
部署前仍要确认素材边界、站点权限和访问范围。
