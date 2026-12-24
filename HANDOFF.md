# 永恒之轮项目交接

更新日期：2026-12-22

## 已完成

- 上线免账号、只读卡查：[https://homekey.top:8463/](https://homekey.top:8463/)。当前 release：`/opt/eternal-wheel-card-lookup/releases/20261222T122556Z`。上一版保留在 `releases/20261222T085126Z`，可回退。
- 收录 270 张结构化卡牌和 2,041 张扫描档案。270 张卡图为 WebP，合计 32,413,562 B；扫描图由 Nginx `/archive/` 复用服务器已有目录，没有重复上传。
- 修正扫描 OCR 数据源：`data/cards/terms.json` 只作为辅助检索词，不再混进 OCR 字段。RapidOCR 重新处理全部 2,041 张：2,033 张有中文 OCR 输出，8 张纯插画档案只识别到编号或插画小字。M2-105、M2-44、M14-20 有少量人工核字修正，规则见 `docs/cards/lookup/scan_ocr_fixes.json`。
- 详情原图按实际比例完整显示，并能在新标签页打开；桌面侧栏保留在结果旁边，筛选和切换卡牌时仍可操作。页头字标、ES 剑形 favicon 和页尾感谢信仰大佬提供资源的文字已保留。
- 更新 `docs/cards/lookup/README.md` 和 `docs/architecture/system_design.md`。

## 验证

- 本机构建清单 SHA-256 全部通过；270 张卡牌与 2,041 张扫描记录的编号唯一，270 张 WebP 共 32,413,562 B。
- 公网 Chromium：打开 M2-105、切换到 S11-B05；完整原图链接打开 `/archive/S11-B05.webp`。M2-105 原图自然尺寸 584×810，M14-20 为 810×580，详情图按比例显示。390px 手机视口没有横向溢出；无 JS 错误或失败请求。
- 8460–8463 首页均为 200，8463 的 `cards.json`、`scans.json`、M2-105 与 M14-20 原图均为 200；POST 为 403。服务器 root 与 `www-data` 对发布清单校验通过，`nginx -t` 成功。

## 待续

- 机器 OCR 未逐张人工校对；存在错字、漏字和顺序问题。详情页已提供完整原图入口，不能把 OCR 当成正式规则文本。后续核字只需在 `scan_ocr_fixes.json` 记录有原图依据的改正，再重建发布。
- M8 90 张补充卡文仍标为未校对；应继续逐卡对照原图。

## 下一步

优先按用户反馈校对长效果和搜索常用卡，将人工改正与机器识别分开记录，并保留完整卡面供再次核对。

## 2026-12-22 白皮书 1.22 优先权连锁与 AI 响应

- 新增共享 `EffectChain`：普通部署、施法和已接入的起动效果进入同一 LIFO 连锁；双方连续让过后才开始结算，结算过程中不能插入新连锁项。GameState 保存优先权、连锁项和当前效果控制者，DuelArena 显示连锁并交替收集玩家/AI 响应。
- 迪亚比露 S12 手动走查：C04 起动后先停在响应窗；双方让过后才扣生命。C02 的费用在连锁结算前保留，连锁清空后再进入真实检索目标选择。AI 在可用时选择 C04 响应，并完成自己的后续目标/让过流程，不再锁死。
- `test_effect_chain.gd`、`test_response.gd`、`test_s12.gd`、`test_s12_manual_ui.gd`、`test_print_duel.gd`、`test_lobby.gd` 通过；截图分别记录 C04 连锁待响应和 C02 目标选择。
- Web 冷载 27,838,700 B。2026-12-22 12:33 UTC 更新私人 `/opt/eternal-wheel` 和公开 `/opt/wheel-auth/game` 的 `index.html`、`index.pck.gz`、`index.js.gz`、`index.wasm.gz`。两处文件 SHA-256 与本机构建一致。回退文件在 `/opt/eternal-wheel-backup-20261222T123320Z` 与 `/root/wheel-auth-game-backup-20261222T123320Z`。各自 2,041 张 `/archive` 图保留；Nginx、wheel 服务、账号和存档未改。
- 匿名复核：私人入口 303、公开登录页 200、公开 PCK 401；Nginx 和 wheel 服务 active。规则书所有自由时机都还没有对应 UI 窗口，AI 的复杂目标选择仍是启发式；后续需按系列逐步补齐并继续用实机对局核对。

## 2026-12-24 卡查全系列补齐与统一检索改造（本地已构建，待上线）

- 新增 [tools/export_missing_archive.py](tools/export_missing_archive.py)，从本机 V4 CMYK PDF 库补齐漏掉的 **19 个系列共 345 张 PDF**（`SP` 151、`G1` 83、`SS` 28、`GG` 23、`JX` 18、`SX` 13、`SD` 8、`PA` 4、`无编号专属` 4、`5TH`/`6TH`/`BX` 各 2、`4TH`/`EL`/`PN`/`T0`/`T2`/`TW`/`YY` 各 1）。[archive/](archive/) 增至 **2,386 张 WebP（184 MB，新增约 35 MB）**，[docs/cards/pdf_archive.json](docs/cards/pdf_archive.json) 同步为 2,386 条。
- 升级 [tools/build_card_lookup.py](tools/build_card_lookup.py)、[docs/cards/lookup/index.html](docs/cards/lookup/index.html) 和 [docs/cards/lookup/app.js](docs/cards/lookup/app.js)：默认视图合并展示 **全部 43 个系列、2,634 张卡牌**（270 结构化 + 2,364 其余扫描档案），不再割裂为两个 Tab；同时保留“结构化数据 270”和“扫描档案 2,386”筛选视图。
- 描述与 OCR 清理：90 张 M8 占位卡剥离 `"完整效果见卡面"` 提示并拆分“已整理关键词 + 未校对识别文字”；新增 [docs/cards/lookup/card_ocr_fixes.json](docs/cards/lookup/card_ocr_fixes.json) 修正 10 张卡 12 处高频明显误识；增加水印/角标清洗及保守的 `auto_name` / `type` 提取（并过滤明显乱码行）。
- 验证：本机构建 278 个文件 SHA-256 校验通过，270 结构化 ID 与 2,386 扫描 ID 全唯一，`app.js` 语法检查通过。
- 遗留与下一步：
  1. 本机当前无 `rapidocr_onnxruntime`，新增 345 张扫描图暂由 Tesseract 生成 OCR，彩底识别质量偏弱；后续安装 RapidOCR 后需对这 345 张重跑高质量 OCR。
  2. M8 90 张与其余扫描卡仍需继续对照原图逐张校对正式卡文。
  3. 确认后可将新版 `dist/` 与新增 345 张 `archive/*.webp` 增量发布到 `server66` 的 `8463` 入口。

### 2026-12-24 RapidOCR 补齐与上线（`releases/20261224T020300Z`）

- 在 `/home/sigma/.cache/ew-archive/venv` 安装 `rapidocr_onnxruntime-1.2.3`，精准清除 345 张新增扫描图的旧 Tesseract 缓存后以 6 并发重跑 RapidOCR（保留原 2,041 张结果）。`auto_name` 覆盖率提升至 **2,371 / 2,386（99.4%）**，`auto_type` 提升至 **1,904 / 2,386（79.8%）**；2,378 张有中文 OCR 输出，仅 8 张纯插画/版权小字。
- 将新增 345 张 WebP 增量上传至 `server66:/opt/wheel-auth/game/archive/`（共 **2,386 张**）；硬链接复用旧版 `images/` 发布新 release `/opt/eternal-wheel-card-lookup/releases/20261224T020300Z` 并原子切换 `current`（保留 `20261222T122556Z` 可回退）。
- 服务器 `root` 与 `www-data` 双端校验 `site.sha256` 全部通过，`nginx -t` 通过。

### 2026-12-24 结构化提取精修、UX 升级与上线（`releases/20261224T021000Z`）

- 修复旧 `auto_type` 粗暴子串匹配错误（原 22 张重叠真值卡错 9 张）：基于关键词栏、`WAR SOUL`、`持续/结界于`、`AP/DP` 和横版比例重做规则，**22/22 真值卡 `type` 与 `ap/dp` 100% 匹配**；`SP-ZHAOYUN`（横版异画战魂）准确标为战魂。
- 新增 `auto_apdp`（859 / 2,386）与基于 270 张真值特征白名单的 `auto_traits`（1,529 / 2,386）；强化尾部 `ILLUS`/版权行清理，M8 残留版权行从 74/90 降至 5/90，并精确归类 12 张纯插画卡（`M13-79..84`、`M14-79..84`）。
- 前端新增 URL 参数同步与分享（`?q=...&card=...`）、按卡号/卡名/系列/攻击力排序、键盘操作（`/`、`←`/`→`、`Esc`）、一键复制分享链接与卡号/卡文；扫描卡详情明确标出“自动提取字段（待核）”。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T021000Z`（保留 `20261224T020300Z` 可回退），双端 SHA-256、`nginx -t` 及公网 8463 全项验证通过，POST 返回 403。

### 2026-12-24 系列分组与卡面全段自动拆分上线（`releases/20261224T022000Z`）

- 新增 [docs/cards/lookup/known_traits.json](docs/cards/lookup/known_traits.json)（整合 67 条真值特征 + 扫描高频特征词），在 [tools/build_card_lookup.py](tools/build_card_lookup.py) 中实现 `parse_card_sections()` 与最大正向特征切分 `split_concatenated_traits()`，把卡面文本自动拆分为独立字段：
  - `parsed_keywords`：关键词与限制（1,973 / 2,386）
  - `parsed_skills`：逐条分开的技能列表，标注 `触发` / `起动` / `自动` / `规则` / `灵石`（2,340 / 2,386）
  - `flavor`：底部风味小字/简介（1,297 / 2,386）
  - `traits`：逐个拆开的独立特征标签（2,064 / 2,386，如 `龙人豪杰` → `龙人` + `豪杰`，`龙武侠四象` → `龙` + `武侠` + `四象`）
- 修复 `M2-01`（`AP/DP` 在特征行上方）和 `M8-13`（尾部纯 ASCII 版权乱码行）的拆分边界，两者现已干净分离。
- 前端升级：系列下拉框按 4 大类（主系列 `M1–M14` 自然数字序 / 核心世代 `G` / 主题预组 `S` / 特典活动 `P / SP / 其他`）使用 `<optgroup>` 分组并显示数量；详情页分层展示独立特征胶囊（点击直接按特征筛选）、关键词徽章、彩色技能条、无标题斜体虚线分隔底部小字及默认折叠的原始 OCR 对照区。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T022000Z`（保留 `20261224T021000Z` 可回退），双端 SHA-256、`nginx -t` 及公网 8463 全项验证通过，POST 返回 403。

### 2026-12-24 逐卡精校 M8 全量 90 张 + 独立关键词拆分上线（`releases/20261224T024000Z`）

- 抽检并拒绝了 3 个 `flash_lite` 子代理生成的批处理覆盖文件（存在混入风味文字/卡名/空技能/错特征等缺陷），已全部删除不予采纳。
- 亲自逐张精校全部 **90 张 M8 未完整转录卡**，写入 [docs/cards/lookup/overrides/m8.json](docs/cards/lookup/overrides/m8.json)：拆分独立 `keywords`、`skills`（按 `触发`/`起动`/`自动`/`规则`/`效果` 归类，清零版权与卡号噪声）、`flavor`（底部小字独立）和 `traits`（战魂缺特征从 46 张降为 **0**）。
- 升级 [tools/build_card_lookup.py](tools/build_card_lookup.py)：新增 `split_keywords()` 将粘连关键词拆为独立标签（如 `G1-01` → `['场上唯一', '瞬间', '先攻', '突袭', '①②变幻『柏骥』']`），并接入 `overrides/*.json` 优先级覆盖机制。
- 将待人工精核的其余 **223 张有缺陷扫描卡** 单独清单化至 [docs/cards/lookup/review_queue.json](docs/cards/lookup/review_queue.json)，方便后续按系列分批手工核对。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T024000Z`（保留 `20261224T022000Z` 可回退），双端 SHA-256、`nginx -t` 及公网 8463 验证通过，POST 返回 403。

### 2026-12-24 全面统一为单一图鉴 Schema（`releases/20261224T025000Z`）

- 消除“已植入游戏 vs 仅扫描”的割裂：在 [tools/build_card_lookup.py](tools/build_card_lookup.py) 中新增 `build_unified_catalog()` 输出统一 `catalog.json`（**2,634 张卡牌、43 个系列，每张完全相同的 25 个字段**）。
- 移除 [docs/cards/lookup/index.html](docs/cards/lookup/index.html) 和 [docs/cards/lookup/app.js](docs/cards/lookup/app.js) 中的三个割裂 Tab；全部卡牌共用同一套筛选、卡片摘要、详情排版（特征独立胶囊可点筛选、关键词徽章、彩色技能条、无标题斜体虚线分隔底部小字、折叠原始识别文本）。
- 增加行尾内嵌 `卡号 + 罕贵度 + ILLUS` 截断清洗与 `auto_name` 括号自动闭合；全量 2,634 张括号未闭合缺陷清零（`0`），覆盖：`traits` 2,256 / `keywords` 2,043 / `skills` 2,622 / `flavor` 1,471 / `ap/dp` 1,061。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T025000Z`（保留 `20261224T024000Z` 可回退），双端 SHA-256、`nginx -t` 及公网 8463 验证通过，POST 返回 403。

### 2026-12-24 分割算法重写与 PDF 覆盖核查（`releases/20261224T032000Z`）

- 核查本机 `/mnt/M/媒体备份_2026-12-11`（含 `H盘保全_2026-12-05`）、`/mnt/M/新建文件夹` 和 `/mnt/G/Downloads`：仅存在 `永恒之轮图鉴-信仰重置_CMYK参考版` 一套完整 PDF 图鉴库（**43 个系列、2,634 张 PDF，已全部导入并扫描**），未发现额外的非 PDF 轻量化图鉴小包。
- 清理了此前被拒绝子代理遗留在根目录的 11 个 `parse_m8*.py` 临时脚本。
- 重写 [tools/build_card_lookup.py](tools/build_card_lookup.py) 的 `strip_ocr_noise()`、`extract_auto_name()` 和 `parse_card_sections()` 句末风味拆分：
  - `footer_in_skill`（技能混入卡号/ILLUS/版权）：**168 → 0**
  - `name_is_sentence`（风味文字被当卡名）：**23 → 8**
  - `possible_flavor_in_skill`：**6 → 4**
  - 救回 `M9-23`、`M9-24`、`M9-51`、`M11-34`、`M11-50`、`M2-18`、`M4-49`、`M6-89`、`G2-26`、`S11-B22` 等典型问题卡；全量 `traits` 2,271、`keywords` 2,059、`skills` 2,622。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T032000Z`（保留 `20261224T025000Z` 可回退），双端 SHA-256、`nginx -t` 及公网 8463 校验通过，POST 返回 403。

### 2026-12-24 绑定独立域名 `el.homekey.top`

- `el.homekey.top` 已解析至 `66.154.125.60`。使用服务器既有 `certbot/certbot:v5.8.0` 签发独立 ECDSA HTTPS 证书（`/var/snap/docker/common/roleplay-demo/certbot/etc/live/el.homekey.top/`，有效期至 `2027-03-24`，自动纳入 `rumu-demo-cert-renew.service` 续期）。
- 新增 `/etc/nginx/conf.d/el-homekey-top.conf`：HTTP 80 → HTTPS 443 跳转；443 指向 `/opt/eternal-wheel-card-lookup/current` 与 `/archive/` → `/opt/wheel-auth/game/archive/`，保留只读限制（`POST 403`）。原 `https://homekey.top:8463/` 兼容入口保持不变。
- `nginx -t` 与 `reload` 通过。

### 2026-12-24 全局修复 OCR 徽章居中错位断句 Bug（`releases/20261224T032500Z`）

- 依据用户截图 `M4-67 摄血护士—艾伦` 定位到全局性问题：左侧垂直居中的技能徽章（`触发` / `起动1` / `自动` / `规则` / `灵石`）在 OCR Y 排序时落入同一句两行文本中间，导致一句话被错误拆成 `[效果] 前半句` + `[触发] 后半句`。
- 在 [tools/build_card_lookup.py](tools/build_card_lookup.py) 的 `parse_card_sections()` 中加入错位徽章回贴与断句缝合逻辑（`M4-67`、`M9-08`、`M9-11`、`M9-15`、`M9-22`、`M9-38` 等全部恢复完整正确，`M9-10` 等独立技能未被误合并）；全站明显断句错位（结尾为 `，、的以玩征` 后跟新徽章）清零为 **`0`**。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T032500Z`，`https://el.homekey.top/` 与 `https://homekey.top:8463/` 同步生效。

### 2026-12-24 合并 V3.3 独有缺失卡图（`releases/20261224T033300Z`）

- 在 `/mnt/TheFirst/永轮图鉴v3.3` 中筛选并新增 [tools/import_v33_missing.py](tools/import_v33_missing.py)，导出 **106 张 V4 PDF 库缺失的独有卡图**（`S8` 47、`S9` 25、`S11` 12、`S10` 7、`PN` 6、`S13` 5、`GG` 1、`M5` 1、`P3` 1、`SP` 1；剔除 C1 文字错乱图、海报说明及 V4 已有基卡的重复 SP/SR）。
- 全站总数增至 **2,740 张卡牌、44 个系列（新解锁 `S10`）**；[archive/](archive/) 与远端 `/opt/wheel-auth/game/archive/` 同步增至 **2,492 张 WebP**。
- 修正 [tools/build_card_lookup.py](tools/build_card_lookup.py) 的 `series_for()` 以识别 `V3.3/<系列>/` 路径；RapidOCR 识别 106 张新卡后发布 `/opt/eternal-wheel-card-lookup/releases/20261224T033300Z`，`https://el.homekey.top/` 与 `https://homekey.top:8463/` 同步生效。

### 2026-12-24 切分 C1 血族联动 5 张拼图为 20 张高清单卡（`releases/20261224T034800Z`）

- 将 V3.3 `C1/` 的 5 张横向拼图精确切分为 **20 张高清单卡 WebP**（`~585×810`：`C1-01`–`C1-18` 含异画 `C1-12ALT`、`C1-13ALT`），替换旧的 5 张拼图记录并上传至 `server66:/opt/wheel-auth/game/archive/`。
- 对照原图逐张人工核对全部 20 张血族联动单卡的卡名、种类、攻防、特征、关键词、技能与底部小字，写入 [docs/cards/lookup/overrides/manual_verified.json](docs/cards/lookup/overrides/manual_verified.json)；同步补充 `血族`、`血腥夜愿`、`战车` 至 [known_traits.json](docs/cards/lookup/known_traits.json) 并跑 RapidOCR 保留原文对照。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T034800Z`，全站总收录升至 **2,760 张卡牌、45 个系列**，`https://el.homekey.top/` 与 `8463` 同步生效。

### 2026-12-24 彩色法力圆球渲染器上线（`releases/20261224T041000Z`）

- 前端 [app.css](docs/cards/lookup/app.css) 与 [app.js](docs/cards/lookup/app.js) 新增彩色法力圆球渲染（`[火2]`/`[水1]`/`[风1]`/`[地2]`/`[光2]`/`[暗2]`/`[无2]` → 七色实体圆球徽章，带 `aria-label` 与属性 `title`；复制文本时自动转为纯文本 `暗2 无2`）。
- 实测基于 RapidOCR 文本框左端圆形区域 HSV 采样在 7 组已知样本上达到 **7/7 100% 准确**（`G2-151` 暗+无、`G2-90` 水/风、`M4-67` 暗+暗、`6TH-01` 火、`5TH-01` 风、`CB-01` 光+光）。
- 先在 [manual_verified.json](docs/cards/lookup/overrides/manual_verified.json) 为全部 8 张截图核对卡（`G2-151`、`G2-150`、`G2-90`、`M4-67`、`CB-01`、`6TH-01`、`6TH-02`、`5TH-01`）写入精确法力圆球标记并核正 `G2-151`（`乐怒嘶喊—庞克` + `Lost ControL! RocK & ROLL!!`）；原子发布至 `releases/20261224T041000Z`。

### 2026-12-24 全站属性徽章自动识别上线（`releases/20261224T041500Z`）

- 解决用户反馈“筛选 `风 + 幻典战灵` 只出现 5 张”的根因：此前 2,490 张扫描卡 `element` 为空，导致属性筛选把非 M1/M8 卡牌全部过滤。
- 在 [tools/build_card_lookup.py](tools/build_card_lookup.py) 中接入 `detect_element_from_badge()`（采样左下角属性徽章 `(0.05, 0.84, 0.18, 0.94)` 的 HSV）：**267 张真值卡实测 `260/267（97.4%）`**，**22 张重叠扫描卡 `22/22（100%）`**。
- 全站 **2,708 / 2,760（98.1%）** 张卡牌完成属性补齐（暗 549、地 543、水 525、火 433、风 337、光 270、无 51；纯插画/横版阵型 52 张留空）。`风 + 幻典战灵` 从 **5 张恢复至 16 张**（覆盖 `M8`/`M9`/`M10`/`M11`/`5TH`/`SP`）。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T041500Z`，`https://el.homekey.top/` 与 `8463` 同步生效。

### 2026-12-24 全面整合 U 盘《永恒之轮王道全牌表 2020-02-17》（`releases/20261224T042500Z`）

- 从 U 盘只读拷贝两份历史数据表至 [docs/cards/sources/](docs/cards/sources/)：
  1. `永恒之轮王道全牌表 3.xls`（2020-02-17 版，**2,632 张唯一卡号**，精确命中现有 `2,587 / 2,760` 张；确认 `M1-34 蠊兵` 另一条异画风味文字为 `“本小姐才不是‘小强’！”`）。
  2. `永恒之轮查卡器_按系列分表 2.xlsx`（旧查卡器 1.48 本地提取，33 个工作表、1,658 条早期编号记录及 3,334 个内嵌媒体素材，留作早期 `AS`/`DF`/`FH`/`GT`/`KS`/`MR`/`QX`/`SA`/`WD`/`ST` 系列对照）。
- 飞书链接 `https://my.feishu.cn/base/NURUbHSZBaqymJsP6kMcScydnVc` 跳转登录页，需账号权限，暂无法匿名抓取。
- 新增 [tools/import_wangdao_json.py](tools/import_wangdao_json.py) 生成 [docs/cards/lookup/wangdao_cards.json](docs/cards/lookup/wangdao_cards.json)，并在 [tools/build_card_lookup.py](tools/build_card_lookup.py) 中设为扫描卡主数据源（优先级：`manual_verified.json` 原图核对 > `王道全牌表` > `RapidOCR`）。
- 全站 **2,760 张 · 45 系列** 现达到：**`verified + reviewed` 2,626 张（95.1%）**、七色法力门槛彩球 **`2,586` 张**、风味小字 **`2,588` 张**、攻防 **`2,585` 张**、特征 **`2,267` 张**、关键词 **`2,425` 张**；前端属性筛选升级为支持双属性匹配，详情门槛栏同步渲染七色实体法力圆球。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T042500Z`，`https://el.homekey.top/` 与 `8463` 同步生效。

### 2026-12-24 导入飞书《永恒之轮卡面收集》71 表与旧查卡器参考图（`releases/20261224T053000Z`）

- 已登录飞书并导出完整 `.base` 快照（配置+数据，解压 28.5 MB JSON，71 张表 / 10,028 条记录）至 [docs/cards/sources/feishu/永恒之轮卡面收集.base](docs/cards/sources/feishu/永恒之轮卡面收集.base)，另存 `00_收集总览.xlsx`、`SA_传说启航.xlsx`、`FH_烽火燎原.xlsx`、`永恒之轮王道全牌表.xls` 与 `王道卡表_原始逐行.json`（核实其 2,632 个唯一卡号与本地 `wangdao_cards.json` 一致）。
- 飞书 Web 端批量下载附件 ZIP 在服务端压缩成功后强制跳 `applink.feishu.cn` 唤起桌面端、无浏览器直链；改用新增脚本 [tools/import_feishu_missing.py](tools/import_feishu_missing.py) 离线提取：
  - 从 `.base` 与 `永恒之轮查卡器_按系列分表 2.xlsx` 提取此前卡查完全缺失的 **1,446 张卡牌**（`SA` 112、`WD` 110、`AS` 113、`DF` 105、`FH` 116、`QX` 117、`KS` 117、`MR` 116、`GT` 175、`S1`–`S7` 89、`SF` 13、`ST` 61、`ST1` 3、`ST2` 62、`ST3` 60、`EL` +23、`S11` +24、`SL` +4、`BX` +4 等）至 `docs/cards/lookup/feishu_missing_cards.json`。
  - 从本地旧查卡器 1.48 Excel 内嵌媒体按行列锚点精确提取 **1,352 张参考 WebP**（`106×149` 缩略图，不覆盖任何现有高清 PDF/V3.3 图），[archive/](archive/) 与远端 `/opt/wheel-auth/game/archive/` 增至 **3,864 张 WebP**。
- 更新 [tools/build_card_lookup.py](tools/build_card_lookup.py)、[docs/cards/lookup/app.js](docs/cards/lookup/app.js) 与 [docs/cards/lookup/app.css](docs/cards/lookup/app.css)：接入 `feishu_missing_cards.json`、新增早期经典系列 `<optgroup>` 分组、增加 94 张无图记录的干净占位与详情保护。
- 全站总数从 **2,760 张 · 45 系列** 跃升至 **4,206 张 · 68 系列**（**+1,446 张 / +23 系列**）。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T053000Z`（保留 `20261224T042500Z` 可回退）；双端 SHA-256、`nginx -t` 及公网 `https://el.homekey.top/` 与 `8463`（含 `SA-01`/`AS-01`/`FH-01`/`GT-01`/`S1-01` WebP）均返回 200，`POST` 返回 403。
- 遗留与下一步：1,352 张早期系列参考图目前为 `106×149` 旧查卡器缩略图，94 张暂无卡图；飞书内另有 `483` 张原图登记与 `213×300` 修复打印候选图（可通过飞书桌面端批量下载附件 ZIP 后增量替换）。

### 2026-12-24 逐张扫查补齐飞书漏网卡图与 3 张超高清 PDF（`releases/20261224T060100Z`）

- 逐张核查飞书 `S4`–`S7`、`S11`、`EL`、`SL`、`KS`、`MR`、`ST2`、`S10`、`AS`、`WD` 的 `修复打印候选` / `原始卡图` 及 `02`/`03` 素材表，共挖出并转换 **18 张新补/升级 WebP**（其中 **10 张此前完全无图**，**8 张画质升级**）：
  - **3 张 `600×828` 超高清 PDF 渲染**：`S11C-20`（新增）、`ST2-61`（新增）、`AS-87`（替换缩略图）。
  - **7 张新增缺失图**：`S6-07`（`431×600`）、`EL-15`、`WD-34`、`WD-91`、`WD-110`、`ST2-08`、`ST2-60`、`ST2-62`（注：`ST2-61` 已计入 PDF，共补齐 10 张）。
  - **7 张 `213×300` 清晰候选图升级**：`AS-23`、`AS-27`、`AS-65`、`AS-113`、`WD-23`、`WD-42`、`WD-106`。
- 全站现为 **4,206 张 · 68 系列，4,122 张有图（98.0%），仅剩 84 张无图**；双端 SHA-256、`nginx -t` 及公网 10 张新图 URL 均返回 200。
- 已确认在飞书内也确实为空的缺失卡：`S4-20`、`S5` 5 张、`S6` 6 张、`S7-94`、`S11` 23 张、`EL` 12 张、`SL` 4 张、`KS` 4 张、`MR` 4 张、`S10` 3 张。

### 2026-12-24 找回 `M1-34 SP 蠊兵` 异画、补齐 6 张零散缺图并升级 `S1`–`S3`（`releases/20261224T062700Z`）

- **找回 `M1-34 SP 蠊兵` 异画（“本小姐才不是‘小强’！”）**：在飞书 `02 原始素材` 中找到 4 份实图，以干净扫描单卡 `298×417` 上线为独立条目 `M1-34SP`（另存 `1080×1440` 实拍备份 `M1-34SP-photo.webp` 及原图 `M1-34.pdf`、`G2-84` 贴吧图于 `docs/cards/sources/feishu/batch3/`）。
- **补齐剩余零散缺图**：`G1-10`（`600×828` PDF）、`M10-62`（`600×828` PDF，并关联重复项 `待识别-王道卡表-832` 死神薛莎）、`M3-113`（`600×838` 高清重建卡面）、`M3-121`（`600×835` 高清重建卡面）、`S8-117`（`600×838` 高清重建卡面）、`DF-01`（`213×298`）、`GT-177`（`213×297`，旧库误标 `GT-117`）；并将飞书错号重复项 `S-85` / `S0-108` 挂接本地已有的 `/archive/S9-85.webp` 与 `/archive/S9-108.webp`。
- **`S1`–`S3` 全量升级**：18 张全部从旧查卡器 `106×149` 缩略图升级为飞书 `213×300` 级清晰图；抽查证实 `S4`/`S5` 内有 133–166 KB 高清卡图。
- 全站最新：**4,207 张 · 68 系列，4,129 张有图（98.1%），仅剩 78 张在飞书内也为空的缺图**；双端 SHA-256、`nginx -t` 及公网 11 张新图 URL 均返回 200。

### 2026-12-24 飞书 1,446 张导入卡全面清洗与 `M1-34` 异画线索补齐（`releases/20261224T054601Z`）

- 排查并修复飞书/旧查卡器导入卡的 7 类系统性解析缺陷（同步更新 [tools/build_card_lookup.py](tools/build_card_lookup.py) 的 `normalize_feishu_fields()` 与 [tools/import_feishu_missing.py](tools/import_feishu_missing.py)）：
  - 双属性黏连拆分为空格分隔（如 `FH-01` `风暗` → `风 暗`），使前端多属性筛选正常命中；全量黏连清零。
  - 数字枚举映射中文：`type` `'3'` → `阵型`（35 张，同时清除 `element='0'`）、`'4'` → `载具`（20 张）、`'5'` → `指示物`（2 张）、`'0'`（5 张）归为 `战魂`；清除脏 `rarity` `'0'`/`'7'`。
  - 特征分隔符 `｜`/`|` 全面拆分（修复 299 张，如 `FH-01` `['鸟', '魔兽']`），`[xxx]专用` 统一为 `『xxx』专用`。
  - 剔除重复混入 `skills` 效果列表的纯特征行（修复 284 张）及飞书内部维护说明噪音（963 条 `"本行仅为代表记录"` 等）。
- 核查服务器 `/opt/wheel-auth/game/archive/`（共 3,865 张 WebP）：`C1-12ALT`、`C1-13ALT`、`CB-01`、`SP-07-ALT1`、`SS-31-ALT1`、`S10-01SP`、`S10-26SP`、`G1-10-SP37` 均返回 HTTP 200；用户所找的 `M1-34 蠊兵` SP 异画（风味：`“本小姐才不是‘小强’！”`）在飞书 `02 原始素材与识别线索` 中登记有来源线索，但 `.base` 快照不含附件二进制，本地与服务器均暂无原图文件，已在 `M1-34` 备注中补齐说明。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T054601Z` 并通过公网校验。

### 2026-12-24 在线卡查流量与加载速度全面优化（`releases/20261224T075508Z`）

- **精简 `catalog.json` + 预压缩 `.gz`**：移除预拼 `search_text`（改由前端内存构建）及重复 `original_image`/空字符串字段，构建时自动预生成 `catalog.json.gz` / `app.js.gz` / `app.css.gz` / `index.html.gz`；`catalog.json` 原始体积从 **`6.20 MB` → `3.6 MB`**，实际公网 gzip 传输仅 **`633,989 B`（`619 KB`，直降 `90.2%`）**。
- **双分辨率 `240px` 网格缩略图**：新增 [tools/build_thumbs.py](tools/build_thumbs.py)，仅对宽 `>240px` 的高清图生成 `quality=68` WebP 缩略图至 `thumbs/`（**2,802 张共 `46.3 MB`**，vs 原图 **`367.1 MB`**，直降 **`87.4%`**；1,328 张 ≤240px 旧图跳过不二次劣化）；上传至 `server66:/opt/wheel-auth/game/thumbs/` 共用一份，网格优先加载 `/thumbs/`，点开详情才拉高清原图。
- **前端体验与文案**：[docs/cards/lookup/app.js](docs/cards/lookup/app.js) 启用内存搜索索引、手机端自适应每页 `24` 张、动态填充 `index.html` 顶部真实系列与卡牌数（修复旧的 `43 个系列、2,634 张卡牌` 文案）。
- **Nginx 加速与缓存**：更新 `server66:/etc/nginx/conf.d/el-homekey-top.conf`（已备份 `/tmp/el-homekey-top.conf.bak`），开启 `gzip on; gzip_static on; gzip_vary on;`，添加 `/thumbs/` 映射，带 `?v=` 的静态文件返回 `Cache-Control: public, max-age=31536000, immutable`，不带 `?v=` 保持 `no-cache`。
- 实测验证：`el.homekey.top` → `200`（`index.html` `2,002 B`），`8463` → `200`，`POST` → `403`；`S8-117` `20.1 KB` vs `171.4 KB`、`G1-10` `19.6 KB` vs `135.6 KB`、`AS-87` `18.7 KB` vs `164.2 KB`。
