# 贡献与协作指南（PR Checklist）

欢迎为《永恒之轮》（Eternal Samsara）提交 Pull Request。本仓库包含 Godot 4.7 可玩版源码、规则引擎、自动化测试、卡查静态站源码及校对数据。

## 目录结构速览

- `project.godot`：Godot 4.7 主工程配置（主场景 `res://scenes/Home.tscn`）
- `core/`：纯逻辑规则引擎、状态机、连锁与伤害结算（**严禁在 UI 层硬编码规则**）
- `scenes/`：主菜单、对战场景、图鉴、UI 组件
- `data/`：内置卡牌与实卡 JSON 数据
- `assets/`：可玩版运行时所需的实卡图、UI 素材与参考图（开箱即用）
- `tests/`：规则引擎与界面回归测试脚本
- `tools/`：Web 封包脚本（`build_web.sh`）、卡查构建器（`build_card_lookup.py`）、密语账号服务（`tools/wheel/`）
- `docs/`：设计、规则、架构、世界观与卡查前端源码（`docs/cards/lookup/`）
- `.agents/`：AI Agent 协作规范与 Godot Skills

> **说明**：体积较大的 `archive/`（2,500+ 张扫描图 WebP）与 `docs/cards/sources/`（历史大表格）未纳入 Git，以保持仓库轻量。Web 构建通过同源 `/archive/` 按需加载扫描图；独立卡查的源码、校对覆盖（`overrides/`）、OCR 缓存与 `wangdao_cards.json` 均已在仓库中。

## 本地运行与闭环封包

1. **安装 Godot 4.7**（如放在 `.runtime/godot-4.7`，可直接执行 `./启动游戏.sh`）。
2. **命令行打开或导入工程**：
   ```bash
   godot-4.7 --headless --import --path .
   godot-4.7 --path . --rendering-method gl_compatibility --resolution 1280x720
   ```
3. **运行单元测试 / 回归测试**（示例）：
   ```bash
   godot-4.7 --headless --path . -s tests/test_print_duel.gd
   ```
4. **Web 封包构建**：
   准备包含 Godot Web 导出模板 `web.zip`、`noto.ttf`、`OFL.txt` 及 `venv`（含 `fonttools`）的构建目录，然后执行：
   ```bash
   bash tools/build_web.sh /abs/path/to/build-dir
   ```
   详细步骤与分发说明见 `docs/architecture/system_design.md`。
5. **重建独立卡查静态站**：
   ```bash
   python3 tools/build_card_lookup.py
   ```
   产物输出到 `docs/cards/lookup/dist/`（默认复用缓存，不强制重新 OCR）。

## 提 PR 前自检

1. 遵循 `AGENTS.md` 中的规则保真原则与 **Living Docs 同步铁律**（改规则/数值/架构/卡面数据时，同步更新 `docs/` 对应文档）。
2. 不要提交 `.godot/`、`.runtime/`、`archive/`、`docs/cards/lookup/dist/` 或任何个人凭证、密钥、账号配置。
3. 尽量保持每个 PR 聚焦一个主题，并在描述中注明已运行的测试或验证步骤。
