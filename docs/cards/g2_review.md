# G2 逐卡检验

[实拍与归档图对读](../../deliverables/G2逐卡检验/index.html) · [校勘明细](../../deliverables/G2逐卡检验/校勘明细.csv) · [待核项](g2_pending.md) · [逐号预期](../../tests/g2_review/reading.psv) · [界面试次](../../tests/g2_review/scenarios.psv) · [独立终态判据](../../tests/g2_review/ui_expectations.psv)

## 核对范围

从 G2-01 至 G2-261，按编号分别读取两组图并与卡表比对。游戏列有 142 张战魂、23 张载具、90 张魔法、6 张阵型。另登记一张 [127SP 异图](/mnt/TheFirst/永轮图鉴v3.3/G2/G2-127SP.jpg)。编号依据、异图和正式规则中的冲突见[待核项](g2_pending.md)。

- [来源索引](../../deliverables/G2逐卡检验/来源索引.csv)记录旧《永轮图鉴 v3.3》同号图、游戏 PDF 衍生图与原 PDF 清单中的散列。两个图像来源可能沿用同一印版，不能算作两份独立裁定。
- 以同号图为主，与王道全牌表、旧查卡资料对照。再核对[白皮书 1.22](../rules/whitepaper_1.22_audit.md)和[旧官网调整存档](https://web.archive.org/web/20160515210935id_/http://el.cncgcg.com/adjust.php)。卡面与官方调整不同时列出适用版本。
- 当前有 69 个编号的 85 个字段进入校勘表。字段包含属性、费用、起动次数、石徽、额外构筑和复刻关系，逐项附原值、新值与依据。调整结果只写游戏数据，原照片、PDF 与历史表保留。
- 效果入口按编号核对，74 项复用 M1，73 项对应 M2，65 项对应 M3，49 项单列。列有对应号的条目仍按 G2 的费用、条件及用语执行。

## 判读与实证

[复测说明](../../tests/g2_review/README.md)给出实卡局的启动命令、样本边界和现场判读方法。[逐号对照实测](../../deliverables/G2逐卡检验/逐号对照实测.csv)收录 212 个印号的场景与断言。表内标明原场景、实际取用的 G2 印号、测试组和已查项。M1 组中直接输入 G2 印号的断言与从 M1 换入 G2 的断言分列。M2、M3 与 G2 名称、特征或去向不相同的版本按对应印次另列判据。

[卡面字段断言](../../tests/g2_review/faces.gd)逐一核对 261 项费用、攻防、属性、石徽、种类和额外标志。下表的第三列记录独立预期。最后一列只列已有专项断言覆盖的环节。检验某段免疫、费用或去向，不能据此推定整张卡在一切局面中正确。

[本包界面专项](../../deliverables/G2逐卡检验/界面专项.csv)登记 128 个局面，其中 128 个已有符合独立预期的阶段实录。[终态核验脚本](../../tests/g2_review/check_ui.py)逐次读取实际点击后的菜单、战位、手牌、墓地、移出区或玩家血量。没有执行的试次单列。一次成功出牌只证明该操作和记录中确实发生的效果。合并版截图及其他包换印的界面记录见[八包逐卡复测](../../deliverables/八包逐卡复测/index.html)。

## 需要区分的读法

- G2-09 的风、水、地三个条件各自检查。风达标必须抽一，水和地可分别放弃。回手和被移出本身不等于被破坏。
- G2-54 的搭载文字依官网对相同题名载具的调整。G2-64、192、206 的范围同样对读调整文本。G2-184 踏浪履采用未限制印号的调整，移出与放回不触发其他效果。限指定版本的勘误按号处理。
- 本来名称按 100.2、202.1、821.1 取印刷题名。G2-52 比 M3-24 多“时空尖兵—”，两印各自计算同名。G2-45 与 M3-19 的照片均作“玛莉蒂丝”，王道表 M3-19 尾字“斯”应按印刷题名纠正。G2-42 的“珀尔”与 M3-121 的“珀耳”另列待核。
- G2-123 的防止伤害段落放大看可辨两个描边笔画，中间褐纹与底色相连。结合 M1-74 对照，按抽二处理。
- G2-55 防守屏障冲突单列。飞翔与进击的授予会分别检查，客户端仍保留项目对防守区存活单位的优先拦截。
- G2-50、73、231、232 等牌写的“任意”“最多”按 832.1、833.1 至少选择一张合法对象。“可以”允许放弃整段。保留无合法对象、满区和提前停止的对照。
- G2-39、73 的规则未要求来源在场，按 209.5.b–c 在墓地仍有效。法力石按 206.6.d 停用未标灵石的效果。G2-73 明写不能失去效果，另验墓地失效差异。
- G2-229 的触发式防止按 209.4.c、824.2 只到该回合结束。后续进场者不追补防止。墓地光二保护与它分别判读。
- G2-197、198 依 303.2.b、303.4、826.3 在使用时先指定公开对象，检视和按次序回底均在结算时操作。检视不满六张或未选到指定特征时，不执行后段。
- G2-197 的同名限制持续至回合结束，限进入对方战区，允许已有单位移动、置石。G2-198 依 804.4 至 804.8 保留石的序号、临时改色和未结算对象，卡牌替换后复查结界。
- G2-186 造成冰霜实伤后令目标失去突袭。原印未写时限，按 209.3.b 至回合结束。
- G2-125 与 M3-115 的真理太阳需要按回合开始触发式效果判断免疫。G2-74 的触发免疫与 G2-73 的神圣伤害限制可同时成立。如果对方战魂或玩家中有任一实际受到神圣伤害，真理太阳本回合失去效果。如果都未受到伤害，则保留护盾四。
- G2-40、232 的数量要求按 836.1 只数主卡组。双色牌按 203.4 计入两色，只有一个牌位。924.5 禁止把具有额外构筑能力的卡牌放入备牌。

## 逐号表

|编号与图|名称及同义来源|本号预期|已跑专项断言|
|---|---|---|---|
|[G2-01](../../deliverables/G2逐卡检验/index.html#G2-01)|查查 · M2-04|舍弃顶牌。奇数费用给一战魂13点火焰，偶数改为自己受3点。|[M2 / M3 对照 · editions](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · manual](../../tests/g2_review/reprint_m23.gd)|
|[G2-02](../../deliverables/G2逐卡检验/index.html#G2-02)|轰巴 · M2-03|每次放+1/-1指示物并防止本回合全部伤害。两次后5/1，回合后仍为5/1。|[M2 / M3 对照 · manual](../../tests/g2_review/reprint_m23.gd)|
|[G2-03](../../deliverables/G2逐卡检验/index.html#G2-03)|火灵巨像 · M1-10|载具限燧族1。破坏己方战魂后组群本回合+2/+2，且免疫对方效果移动。|[M1 对照 · crew](../../tests/g2_review/reprint_m1.py)|
|[G2-04](../../deliverables/G2逐卡检验/index.html#G2-04)|火云萨满 · M1-05|进场可从整副卡组选择一张火属性卡舍弃，再洗牌。不限于战魂。|[M1 对照 · entry](../../tests/g2_review/reprint_m1.py)、[M1 对照 · flame](../../tests/g2_review/reprint_m1.py)|
|[G2-05](../../deliverables/G2逐卡检验/index.html#G2-05)|烈焰锻造师 · M2-02|进场可从整副卡组找复燃或炎狱火海，展示入手并洗牌。|[原印触发数量、起动、攻防或特征](../../tests/g2_review/print_rules.gd)、[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-06](../../deliverables/G2逐卡检验/index.html#G2-06)|炎狱督军 · M1-11|墓地达到四张赤炎战魂可从手牌放置。进场可给任一战魂5点火焰。|[M1 对照 · entry](../../tests/g2_review/reprint_m1.py)、[M1 对照 · flame](../../tests/g2_review/reprint_m1.py)|
|[G2-07](../../deliverables/G2逐卡检验/index.html#G2-07)|斗龙长老—怒苍 · M1-12|火2无2变幻斗龙。进场可弃一手牌后指定任一玩家受4点火焰。|[M1 对照 · entry](../../tests/g2_review/reprint_m1.py)、[M1 对照 · flame](../../tests/g2_review/reprint_m1.py)|
|[G2-08](../../deliverables/G2逐卡检验/index.html#G2-08)|斗龙长老—怒苍（升龙） · M1-13|火2无2变幻斗龙。移出任一墓地一张魔法后给一战魂3点火焰。|[M1 对照 · entry](../../tests/g2_review/reprint_m1.py)、[M1 对照 · martial](../../tests/g2_review/reprint_m1.py)|
|[G2-09](../../deliverables/G2逐卡检验/index.html#G2-09)|火凤|仅破坏时分别查风1必抽一、水1可破坏一张魔法、地1可破坏一张战魂。|[破坏、战斗及实际离场](../../tests/g2_review/fire.gd)、[原印触发数量、起动、攻防或特征](../../tests/g2_review/print_rules.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-09)|
|[G2-10](../../deliverables/G2逐卡检验/index.html#G2-10)|少年怒帝—李玄飞 · M3-01 [待核](g2_pending.md)|两项起动各一次。分别破坏己方机械战魂、暗属性战魂后各+3/+3，防止所有特殊伤害。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · manual](../../tests/g2_review/reprint_m23.gd)|
|[G2-11](../../deliverables/G2逐卡检验/index.html#G2-11)|双尾火狐 · M3-04|送墓可破坏对方一张魔法。不限从战场送墓。|[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-12](../../deliverables/G2逐卡检验/index.html#G2-12)|四尾火狐 · M3-05|火1无1变幻火狐。送墓时可对任一战魂造成3点火焰。|[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-13](../../deliverables/G2逐卡检验/index.html#G2-13)|六尾火狐 · M3-06|己回合移出己墓一牌给己方战魂+1/+0指示物。送墓可移出自身检视顶六找妖精战魂入手再洗牌。|[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-14](../../deliverables/G2逐卡检验/index.html#G2-14)|千年妖姬—阿紫 · M3-07|进场可把敌方一战魂移到己方战区，结束时回拥有者手牌。|[M2 / M3 对照 · control](../../tests/g2_review/reprint_m23.gd)|
|[G2-15](../../deliverables/G2逐卡检验/index.html#G2-15)|杀意怒帝—李玄飞 [待核](g2_pending.md)|打伤对方玩家可弃敌顶四。每张战魂可破坏敌方一战魂，每张魔法可随机移出敌一手牌。战斗阶段免疫敌效。|[破坏、战斗及实际离场](../../tests/g2_review/fire.gd)、[战斗阶段与免疫时段](../../tests/g2_review/battle_step.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-15)|
|[G2-16](../../deliverables/G2逐卡检验/index.html#G2-16)|沉寂怒帝|破坏战魂可给战魂5点火焰，另每有火战魂被破坏可给一位玩家1点火焰。两次触发分别选择。|[破坏、战斗及实际离场](../../tests/g2_review/fire.gd)、[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-16)|
|[G2-17](../../deliverables/G2逐卡检验/index.html#G2-17)|焚杀刺客 · M2-07|离场可看己顶五，选一至二张舍弃，剩余按指定顺序放回顶。|[M2 / M3 对照 · events](../../tests/g2_review/reprint_m23.gd)|
|[G2-18](../../deliverables/G2逐卡检验/index.html#G2-18)|宅神—多诺 · M1-31|可从手牌结界己方载具，组群+0/+2且不能被对方卡牌效果移动。|[M1 对照 · crew](../../tests/g2_review/reprint_m1.py)|
|[G2-19](../../deliverables/G2逐卡检验/index.html#G2-19)|魔鬼参谋—雪凌 · M1-33|己方海底人载具+1/+1，可把己方场上一战魂结界于载具。|[M1 对照 · crew](../../tests/g2_review/reprint_m1.py)|
|[G2-20](../../deliverables/G2逐卡检验/index.html#G2-20)|铁血队长—蓝斯 · M1-32|水1无2变幻蓝斯。可从手牌结界己方载具，组群+2/+0。|[M1 对照 · crew](../../tests/g2_review/reprint_m1.py)|
|[G2-21](../../deliverables/G2逐卡检验/index.html#G2-21)|童颜大副—惠妮 · M3-30|水2可将手牌的惠妮与己方法力区原种类为载具的牌替换。闪现另查。|[按本号实测边界](../../tests/g2_review/boundaries.gd)|
|[G2-22](../../deliverables/G2逐卡检验/index.html#G2-22)|F23—逆戟鲸 · M1-29|海底人载具3。交战的战魂或载具本回合失去效果和战斗修正。|[M1 对照 · crew](../../tests/g2_review/reprint_m1.py)、[M1 对照 · dark](../../tests/g2_review/reprint_m1.py)|
|[G2-23](../../deliverables/G2逐卡检验/index.html#G2-23)|F23L—铁鳍 · M2-19|破坏的牌移出。打伤玩家后可给任一战魂或载具等量物理伤害。|[M2 / M3 对照 · attack](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)|
|[G2-24](../../deliverables/G2逐卡检验/index.html#G2-24)|J81—蓝海豚 · M1-28|海底人载具1。破坏时可使乘员回手，然后抽一张。|[按本号实测边界](../../tests/g2_review/boundaries.gd)|
|[G2-25](../../deliverables/G2逐卡检验/index.html#G2-25)|J81R—银影 · M1-30|海底人载具2。进场可从顶四选海底人卡，展示入手并洗牌。|[M1 对照 · entry](../../tests/g2_review/reprint_m1.py)|
|[G2-26](../../deliverables/G2逐卡检验/index.html#G2-26)|R00—潜龙 · M3-31|允许海底人或谋士六人。己方已受20点伤害时手牌无属性费用减三，无乘员时-6防。|[乘员搭载限制](../../tests/g2_review/print_rules.gd)、[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)|
|[G2-27](../../deliverables/G2逐卡检验/index.html#G2-27)|T36—座头鲸 · M2-18|海底人载具4。组群防所有特殊伤害，额外搭载己方战魂起动一次。|[原印触发数量、起动、攻防或特征](../../tests/g2_review/print_rules.gd)、[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)|
|[G2-28](../../deliverables/G2逐卡检验/index.html#G2-28)|黑旗舰长—贝鲁夫 · M1-26|墓地深渊水手可搭载。另一项破坏己方战魂后对战魂或载具造成2点物理。|[M1 对照 · crew](../../tests/g2_review/reprint_m1.py)、[M1 对照 · entry](../../tests/g2_review/reprint_m1.py)|
|[G2-29](../../deliverables/G2逐卡检验/index.html#G2-29)|深渊魔人 · M3-26|作为乘员载具+1/+1。进场可将己方墓地同名战魂结界于己方载具。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · binding](../../tests/g2_review/reprint_m23.gd)|
|[G2-30](../../deliverables/G2逐卡检验/index.html#G2-30)|深渊水手 · M1-27|深渊水手军团50，闪现。作为乘员载具+1/+1。|[M1 对照 · entry](../../tests/g2_review/reprint_m1.py)|
|[G2-31](../../deliverables/G2逐卡检验/index.html#G2-31)|铁甲蟹兵 · M2-20|铁甲蟹兵军团50，瞬间、防守。载具所造成的伤害+1。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)|
|[G2-32](../../deliverables/G2逐卡检验/index.html#G2-32)|霸道要塞—铁壳堡 · M2-23|黑潮载具6。每回合可起动三次，对一位玩家或场上一张战魂造成1点火焰。|[M2 / M3 对照 · manual](../../tests/g2_review/reprint_m23.gd)|
|[G2-33](../../deliverables/G2逐卡检验/index.html#G2-33)|深渊巨蛟—毒浪 · M3-28|己方黑潮载具对卡牌造成战斗伤害时移出受伤牌，不要求致死。|[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)|
|[G2-34](../../deliverables/G2逐卡检验/index.html#G2-34)|渊狱巨蛟要塞—毒浪|对卡牌造成战斗伤害可移出该牌，成功后按该牌合计费用治疗己方玩家。|[破坏、战斗及实际离场](../../tests/g2_review/fire.gd)、[专项点击 3 组](../../deliverables/八包逐卡复测/index.html#G2-34)|
|[G2-35](../../deliverables/G2逐卡检验/index.html#G2-35)|鱼雷虎鲨 · M1-23|黑潮载具1。只移出被此卡破坏的战魂。|[M1 对照 · flame](../../tests/g2_review/reprint_m1.py)|
|[G2-36](../../deliverables/G2逐卡检验/index.html#G2-36)|无敌旗舰—海煞号 · M1-24|被此卡破坏的战魂移出。己回合可从己墓回收防御力不超过3的载具。|[M1 对照 · entry](../../tests/g2_review/reprint_m1.py)、[M1 对照 · flame](../../tests/g2_review/reprint_m1.py)、[M1 对照 · martial](../../tests/g2_review/reprint_m1.py)|
|[G2-37](../../deliverables/G2逐卡检验/index.html#G2-37)|绝对无敌旗舰—海煞号改 · M2-24|黑潮载具6。组群破坏的牌移出，己回合可攻击两次，具有突袭。|[M2 / M3 对照 · attack](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)|
|[G2-38](../../deliverables/G2逐卡检验/index.html#G2-38)|最强·最恶·无敌旗舰—真·海煞号 · M3-29|黑潮载具不限数量。组群破坏的牌移出，可把己方场上和墓地任意数量的黑潮战魂搭载。|[乘员搭载限制](../../tests/g2_review/print_rules.gd)、[M2 / M3 对照 · attack](../../tests/g2_review/reprint_m23.gd)|
|[G2-39](../../deliverables/G2逐卡检验/index.html#G2-39)|战争与智慧之女神—雅典娜|有英灵时自身免疫。黄道卫士+3/+3且免己方非水效果，本卡在场或墓地时，己墓中非黄道牌不能移动。弃卫士破坏敌方费用和防御均至少8的战魂。|[区域限制及结算复核](../../tests/g2_review/zones.gd)、[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[四区选材、减费、同时进场、顶十二、免疫、原费用和完整防御](../../tests/g2_review/zodiac.gd)、[专项点击 3 组](../../deliverables/八包逐卡复测/index.html#G2-39)|
|[G2-40](../../deliverables/G2逐卡检验/index.html#G2-40)|女神之传言者—猫头鹰|主卡组至少20卫士。把己方三个不同名卫士回底，额外同时放猫头鹰和雅典娜。顶十二选至多五黄道，水2无3视场面减无3。|[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[四区选材、减费、同时进场、顶十二、免疫、原费用和完整防御](../../tests/g2_review/zodiac.gd)、[专项点击 3 组](../../deliverables/八包逐卡复测/index.html#G2-40)|
|[G2-41](../../deliverables/G2逐卡检验/index.html#G2-41)|黄道卫士—陶尔 · M3-118|进场给己方一战魂本回合+2/+2和对方魔法免疫。不是可选触发。|[M2 / M3 对照 · editions](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-42](../../deliverables/G2逐卡检验/index.html#G2-42)|黄道卫士—珀尔塞福涅 · M3-121 [待核](g2_pending.md)|防守、无2变幻黄道卫士。进场可治疗任一玩家或战魂3点。|[实印题名、同名构筑与场上唯一，珀尔形态变幻](../../tests/g2_review/editions.gd)、[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-43](../../deliverables/G2逐卡检验/index.html#G2-43)|黄道卫士—阿斯托利亚 · M1-20|免疫对方战魂效果，交战战魂本回合失去效果和战斗修正。|[M1 对照 · crew](../../tests/g2_review/reprint_m1.py)、[M1 对照 · dark](../../tests/g2_review/reprint_m1.py)|
|[G2-44](../../deliverables/G2逐卡检验/index.html#G2-44)|黄道卫士—奇伦 · M3-20|水2无2己方英灵战魂进场可从手牌放置。另破坏己方一魔法后给玩家或战魂3点物理。|[M2 / M3 对照 · events](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · removal](../../tests/g2_review/reprint_m23.gd)|
|[G2-45](../../deliverables/G2逐卡检验/index.html#G2-45)|黄道卫士—玛莉蒂丝 · M3-19|进场可检视己顶六，选任意数量的每张合计费不超过2的牌，展示入手再洗牌。|[实印题名、同名构筑与场上唯一，珀尔形态变幻](../../tests/g2_review/editions.gd)、[M2 / M3 对照 · editions](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-46](../../deliverables/G2逐卡检验/index.html#G2-46)|智龙长老—睿穹 · M2-11|水2无2变幻智龙。进场可弃一手牌后回收己墓玄术魔法。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-47](../../deliverables/G2逐卡检验/index.html#G2-47)|智龙长老—睿穹（升龙） · M2-12|展示己顶二，选一张魔法入手，其余自定次序回底，随后给战魂3点冰霜。|[M2 / M3 对照 · manual](../../tests/g2_review/reprint_m23.gd)|
|[G2-48](../../deliverables/G2逐卡检验/index.html#G2-48)|云麒麟|火1、地1、风1分别加2/2并赋予进击、再生3、飞翔。三者可叠加。|[法力条件、护盾与关键词](../../tests/g2_review/angels.gd)、[专项点击 4 组](../../deliverables/八包逐卡复测/index.html#G2-48)|
|[G2-49](../../deliverables/G2逐卡检验/index.html#G2-49)|希露德·达克尔 · M1-21 [待核](g2_pending.md)|作为乘员给载具+2/+0。可起动回手一次、搭载己方载具三次。|[M1 对照 · crew](../../tests/g2_review/reprint_m1.py)|
|[G2-50](../../deliverables/G2逐卡检验/index.html#G2-50)|时空方舟—无限冒险号|无限载具。有己方达克尔战魂时无属性减三。暂离到结束时返回，可搭载任意移出战魂。|[搭载、真实伤害及乘员去向](../../tests/g2_review/fleet.gd)、[乘员与宿主入链来源、四步指定与各自次数](../../tests/g2_review/passenger.gd)、[乘员搭载限制](../../tests/g2_review/print_rules.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-50)|
|[G2-51](../../deliverables/G2逐卡检验/index.html#G2-51)|行星船长—萨古夫 · M3-23|起动一次，本回合加场上选定载具当时的攻击力，防御不变。|[按本号实测边界](../../tests/g2_review/boundaries.gd)|
|[G2-52](../../deliverables/G2逐卡检验/index.html#G2-52)|时空尖兵—暴烈怒涛号 · M3-24|人类载具3。手牌或墓地人类兼机械可搭载，打伤玩家可将任意乘员解放到战区。|[实印题名、同名构筑与场上唯一，珀尔形态变幻](../../tests/g2_review/editions.gd)、[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)|
|[G2-53](../../deliverables/G2逐卡检验/index.html#G2-53)|钢铁暴风—基德 [待核](g2_pending.md)|水2，对方费用至少5的牌进入战区时可放己方手牌原费不超过6的星舰，搭载基德后抽二。|[搭载、真实伤害及乘员去向](../../tests/g2_review/fleet.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-53)|
|[G2-54](../../deliverables/G2逐卡检验/index.html#G2-54)|时空先锋—突击奋进号 · M2-15|按官网海盗载具3。战斗伤害可移出一方顶二，可起动对战魂或载具造成3点火焰。|[乘员搭载限制](../../tests/g2_review/print_rules.gd)、[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · manual](../../tests/g2_review/reprint_m23.gd)|
|[G2-55](../../deliverables/G2逐卡检验/index.html#G2-55)|时空极客—宇际踏浪号 [待核](g2_pending.md)|机械兼海盗载具2。攻击区免疫非水效果且不可被攻击。原印另有穿过护卫攻击敌攻击区五费以上单位条款。|[搭载、真实伤害及乘员去向](../../tests/g2_review/fleet.gd)、[乘员搭载限制](../../tests/g2_review/print_rules.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-55)|
|[G2-56](../../deliverables/G2逐卡检验/index.html#G2-56)|时空侠盗—永动探索号|搭载机械兼海盗后可给敌战魂或载具5点物理。受伤目标本回合失特征，免疫载具及战魂效果。|[搭载、真实伤害及乘员去向](../../tests/g2_review/fleet.gd)、[乘员搭载限制](../../tests/g2_review/print_rules.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-56)|
|[G2-57](../../deliverables/G2逐卡检验/index.html#G2-57)|时空浪人—蓝曜穿梭号|机械兼海盗载具3。己方机械载具获得护盾3，有乘员时防止己方玩家全部特殊伤害。|[搭载、真实伤害及乘员去向](../../tests/g2_review/fleet.gd)、[乘员搭载限制](../../tests/g2_review/print_rules.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-57)|
|[G2-58](../../deliverables/G2逐卡检验/index.html#G2-58)|龙公主—水莲 · M3-16|己方法力石产生任意属性的单点法力。能从己方手牌放置特定法力费用为1的战魂。|[按本号实测边界](../../tests/g2_review/boundaries.gd)|
|[G2-59](../../deliverables/G2逐卡检验/index.html#G2-59)|贤龙长老—幽空 · M3-17|进场可从整副己方卡组找玄术或玄兵魔法，展示入手再洗牌。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-60](../../deliverables/G2逐卡检验/index.html#G2-60)|贤龙长老—幽空（升龙） · M3-18|己方玄兵或玄术魔法每送墓一张可抽一，不能把同时具两个特征的一张算两次。|[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-61](../../deliverables/G2逐卡检验/index.html#G2-61)|岚龙 · M3-119|火1进场可使战魂或魔法回手，水1手牌和场上无属性费用减一，地1获得+2/+2和先攻。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-62](../../deliverables/G2逐卡检验/index.html#G2-62)|英仙—帕尔修斯 · M2-25 [待核](g2_pending.md)|风2无2，从己墓回收屠魔圣剑—哈帕再由手牌放置自身。|[按本号实测边界](../../tests/g2_review/boundaries.gd)|
|[G2-63](../../deliverables/G2逐卡检验/index.html#G2-63)|圣诞少女—普露丝 · M3-32|进场时本回合保护其他己方飞马或精灵战魂免伤。仅12月和1月自身+2/+0。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-64](../../deliverables/G2逐卡检验/index.html#G2-64)|无双龙—诸葛亮 · M3-33|己方计魔法送墓可移出敌顶五。风3无4起动一次可从卡组任取二张入手并洗牌。|[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-65](../../deliverables/G2逐卡检验/index.html#G2-65)|工神—黄月英 · M3-34|进场可检视顶八拿一张机械或计，展示入手后洗牌。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-66](../../deliverables/G2逐卡检验/index.html#G2-66)|木牛·全陆地制霸型 · M3-35|战斗伤害可放4/1风机械战斗叽。每个己方战斗叽被破坏可给一位玩家4点火焰。|[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)|
|[G2-67](../../deliverables/G2逐卡检验/index.html#G2-67)|云霄娘娘—青鸾 · M3-36|场上送墓可展示至娘娘牌，选已展示的一张妖精入手，洗牌。|[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-68](../../deliverables/G2逐卡检验/index.html#G2-68)|碧霄娘娘—花翎鸟 · M3-37|场上送墓可展示至娘娘牌，选择展示的二张妖精舍弃，洗牌后抽二。|[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-69](../../deliverables/G2逐卡检验/index.html#G2-69)|森之白狐—葛叶 · M3-38|自身从场上回卡组底，然后在己方妖精或魔法师战魂上放三个+1/+1指示物。|[按本号实测边界](../../tests/g2_review/boundaries.gd)|
|[G2-70](../../deliverables/G2逐卡检验/index.html#G2-70)|圆桌骑士—贝德维尔 · M3-39|进场可使场上一张带灵魂武装能力的卡牌回手。|[M2 / M3 对照 · binding](../../tests/g2_review/reprint_m23.gd)|
|[G2-71](../../deliverables/G2逐卡检验/index.html#G2-71)|醍醐天使|风1且防止战斗伤害时，令敌方一张战魂本回合不能攻击。|[法力条件、护盾与关键词](../../tests/g2_review/angels.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-71)|
|[G2-72](../../deliverables/G2逐卡检验/index.html#G2-72)|神怡天使 [待核](g2_pending.md)|风1且防止任意伤害时可回手，不只限战斗伤害。|[法力条件、护盾与关键词](../../tests/g2_review/angels.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-72)|
|[G2-73](../../deliverables/G2逐卡检验/index.html#G2-73)|灵魂漩涡—雷迪克|风2且防止战斗伤害时，可从卡组选至多两张攻击力5的虚华或空暝战魂入战区，再洗牌。自身不能失去效果或由场、墓回卡组。在场或墓地时对方玩家不能受神圣伤害。|[区域限制及结算复核](../../tests/g2_review/zones.gd)、[神圣伤害与代受](../../tests/g2_review/divine.gd)、[法力条件、护盾与关键词](../../tests/g2_review/angels.gd)、[原印触发数量、起动、攻防或特征](../../tests/g2_review/print_rules.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-73)|
|[G2-74](../../deliverables/G2逐卡检验/index.html#G2-74)|晴空暴风—玛帕罗尼|己方虚华或空暝战魂得到飞翔与进击，自身免疫敌方触发式效果。|[免疫类别、控制者和时段](../../tests/g2_review/scope.gd)、[法力条件、护盾与关键词](../../tests/g2_review/angels.gd)、[回合开始触发、神圣伤害、免疫、失效及护盾](../../tests/g2_review/editions.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-74)|
|[G2-75](../../deliverables/G2逐卡检验/index.html#G2-75)|白杨护卫 · M1-45|防止自身全部特殊伤害，起动一次给己方战魂本回合+2/-2。|[M1 对照 · earth](../../tests/g2_review/reprint_m1.py)|
|[G2-76](../../deliverables/G2逐卡检验/index.html#G2-76)|翠竹乐师 · M2-36|只有使用进场可令场上战魂本回合+0/+5。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-77](../../deliverables/G2逐卡检验/index.html#G2-77)|铁梅巨鹿 · M3-52|己方植物战魂得到+0/+1，包含自身。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)|
|[G2-78](../../deliverables/G2逐卡检验/index.html#G2-78)|藤牙战虎 · M3-51|受战斗伤害可对一位玩家造成等于自身防御力的自然伤害。|[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)|
|[G2-79](../../deliverables/G2逐卡检验/index.html#G2-79)|云松护卫 · M1-46|起动一次给己方战魂本回合-2/+2。|[M1 对照 · earth](../../tests/g2_review/reprint_m1.py)|
|[G2-80](../../deliverables/G2逐卡检验/index.html#G2-80)|异世传承女神—爱丽丝之种 · M2-38|五次防守。使用进场可将己墓全洗入卡组，治疗30并抽七。地5无3令己方全战魂+5/+5。|[防守累计次数](../../tests/g2_review/print_rules.gd)、[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-81](../../deliverables/G2逐卡检验/index.html#G2-81)|终·虫巢霸护帝—猎戈利|地2，战魂或灵石进场可从卡组放置末地虫巢至魔法区并洗牌。战魂起动一次把己墓四张甲系战魂回底，本回合+4/+4、免敌战魂效果且造成伤害不能防止。|[不可防止的适用范围](../../tests/g2_review/prevention.gd)、[地二检索、甲系回底、圣域限制与沙怒移区](../../tests/g2_review/sand.gd)、[乘员与宿主入链来源、四步指定与各自次数](../../tests/g2_review/passenger.gd)、[专项点击 3 组](../../deliverables/八包逐卡复测/index.html#G2-81)|
|[G2-82](../../deliverables/G2逐卡检验/index.html#G2-82)|捕风 · M1-37|离场且我方石少时，可看顶六，放一张沙怒至法力区，洗牌。|[M1 对照 · earth](../../tests/g2_review/reprint_m1.py)|
|[G2-83](../../deliverables/G2逐卡检验/index.html#G2-83)|巨颚 · M1-38|六人载具，己回合一次把一张原沙怒石移至战区并补顶一为石。|[M1 对照 · crew](../../tests/g2_review/reprint_m1.py)、[M1 对照 · stone_delays](../../tests/g2_review/reprint_m1.py)|
|[G2-84](../../deliverables/G2逐卡检验/index.html#G2-84)|蠊兵 · M1-34|离场可使己方一石回手，然后补己方顶一为石。|[M1 对照 · earth](../../tests/g2_review/reprint_m1.py)|
|[G2-85](../../deliverables/G2逐卡检验/index.html#G2-85)|沙蚯 · M1-42|一人甲系载具。己墓至少三张沙怒时灵石起动移至战区，再可对攻击区战魂造成30点物理伤害。|[原印触发数量、起动、攻防或特征](../../tests/g2_review/print_rules.gd)、[M1 对照 · earth](../../tests/g2_review/reprint_m1.py)|
|[G2-86](../../deliverables/G2逐卡检验/index.html#G2-86)|跳雷 · M1-41|己墓至少两张甲系时灵石起动移至战区，然后对场上一张战魂造成3点物理伤害。|[M1 对照 · earth](../../tests/g2_review/reprint_m1.py)、[M1 对照 · stone_delays](../../tests/g2_review/reprint_m1.py)|
|[G2-87](../../deliverables/G2逐卡检验/index.html#G2-87)|蝎王 · M1-43|起动一次交换一张手牌与己方一石。组群对战魂造成战斗伤害时破坏该战魂。|[M1 对照 · crew](../../tests/g2_review/reprint_m1.py)、[M1 对照 · stone_delays](../../tests/g2_review/reprint_m1.py)|
|[G2-88](../../deliverables/G2逐卡检验/index.html#G2-88)|蚁狮 · M2-43|可破坏己方三地石使自身从手牌入战区，进场可移出一张场上魔法。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-89](../../deliverables/G2逐卡检验/index.html#G2-89)|葬甲 · M1-35|离场可破坏己方一石，然后补顶一为石。|[M1 对照 · earth](../../tests/g2_review/reprint_m1.py)|
|[G2-90](../../deliverables/G2逐卡检验/index.html#G2-90)|岩龟 · M3-56|双防守。火1时+2/+2并获进击，水1时另+2/+2并获突袭。风1起动一次令己方一张战魂本回合免敌方卡牌效果。|[防守累计次数](../../tests/g2_review/print_rules.gd)、[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)|
|[G2-91](../../deliverables/G2逐卡检验/index.html#G2-91)|斯巴达斗魂—卡萨斯 · M3-47|地1无2变幻卡萨斯，自身免疫敌方卡牌效果。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)|
|[G2-92](../../deliverables/G2逐卡检验/index.html#G2-92)|黑钻圣甲 · M3-54|免疫战魂效果。地2无1灵石起动，与己方一张虫人战魂替换。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)|
|[G2-93](../../deliverables/G2逐卡检验/index.html#G2-93)|参天巨木守护神—桉杏 [待核](g2_pending.md)|地2无2从己方手、场、墓移出云松护卫和白杨护卫，各一张，自额外入战区。被敌牌破坏送墓可使己方移出区木灵战魂回底，再由墓地入战区。|[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[多区移出、所需单位、原位腾格、额外放置及后续效果](../../tests/g2_review/extra.gd)、[专项点击 3 组](../../deliverables/八包逐卡复测/index.html#G2-93)|
|[G2-94](../../deliverables/G2逐卡检验/index.html#G2-94)|无尽森海守护神—轻木|双防守。地2无1移出翠竹乐师和铁梅巨鹿，从额外入战区。起动两次，每次将己方移出区木灵战魂回底，使己方战魂本回合+0/+10且不能攻防互换。|[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[防守累计次数](../../tests/g2_review/print_rules.gd)、[多区移出、所需单位、原位腾格、额外放置及后续效果](../../tests/g2_review/extra.gd)、[专项点击 3 组](../../deliverables/八包逐卡复测/index.html#G2-94)|
|[G2-95](../../deliverables/G2逐卡检验/index.html#G2-95)|斯罗·十字骷髅|地2无1变幻斯罗。地2起动两次，敌场有六费以上卡时本回合改为14/14，免战魂及魔法效果，伤害不能防止或代受。|[不可防止的适用范围](../../tests/g2_review/prevention.gd)、[攻防变更、神圣与火焰实伤、免疫、防守例外及代受](../../tests/g2_review/silo.gd)、[乘员与宿主入链来源、四步指定与各自次数](../../tests/g2_review/passenger.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-95)|
|[G2-96](../../deliverables/G2逐卡检验/index.html#G2-96)|斯罗·双重准星 [待核](g2_pending.md)|地2无1变幻斯罗。起动两次，每次给敌战魂或载具3点火焰伤害，实际受伤者、己场卡、己卡组和己玩家本回合免防守以外的起动式效果。|[攻防变更、神圣与火焰实伤、免疫、防守例外及代受](../../tests/g2_review/silo.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-96)|
|[G2-97](../../deliverables/G2逐卡检验/index.html#G2-97)|鬼王—钢多 · M1-82|起动一次把自身移为法力石，再移动己方一张原圣骸石至战区。|[指定圣骸石、原位与换位、同名、乘员及免疫](../../tests/g2_review/pilots.gd)、[M1 对照 · relics](../../tests/g2_review/reprint_m1.py)|
|[G2-98](../../deliverables/G2逐卡检验/index.html#G2-98)|不破 · M1-76|起动一次代一位玩家或场上一张战魂承受本回合下一次伤害。|[M1 对照 · transfers](../../tests/g2_review/reprint_m1.py)|
|[G2-99](../../deliverables/G2逐卡检验/index.html#G2-99)|魔兽—丝丝美 · M1-81|起动一次自身移为法力石，再把己方一张原圣骸石移回战区。|[指定圣骸石、原位与换位、同名、乘员及免疫](../../tests/g2_review/pilots.gd)、[M1 对照 · relics](../../tests/g2_review/reprint_m1.py)|
|[G2-100](../../deliverables/G2逐卡检验/index.html#G2-100)|光界剑豪—丝丝美 [待核](g2_pending.md)|光2无2变幻丝丝美。起动一次换出原圣骸石，在战区、法力区或墓地时可令场上超级飞❤断回手，同一效果每回合限一次。|[指定圣骸石、原位与换位、同名、乘员及免疫](../../tests/g2_review/pilots.gd)、[战区、石与墓地回收超极飞断共享次数](../../tests/g2_review/pilots.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-100)|
|[G2-101](../../deliverables/G2逐卡检验/index.html#G2-101)|圣域军督—凯文|光2无2变幻凯文。起动一次换出原圣骸石，作石时保护己方真破苍★雷免受对方触发式和起动式效果。|[免疫类别、控制者和时段](../../tests/g2_review/scope.gd)、[指定圣骸石、原位与换位、同名、乘员及免疫](../../tests/g2_review/pilots.gd)、[真破苍雷对起动、触发及其他效果的免疫差异](../../tests/g2_review/pilots.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-101)|
|[G2-102](../../deliverables/G2逐卡检验/index.html#G2-102)|飞断 · M1-75|自身伤害不能被防止，所破坏的战魂移出游戏。|[不可防止的适用范围](../../tests/g2_review/prevention.gd)、[M1 对照 · flame](../../tests/g2_review/reprint_m1.py)、[M1 对照 · transfers](../../tests/g2_review/reprint_m1.py)、[按本号实测边界](../../tests/g2_review/boundaries.gd)|
|[G2-103](../../deliverables/G2逐卡检验/index.html#G2-103)|苍雷 · M1-77|起动一次给一张场上战魂本回合先攻。|[M1 对照 · transfers](../../tests/g2_review/reprint_m1.py)|
|[G2-104](../../deliverables/G2逐卡检验/index.html#G2-104)|飞断&苍雷 · M3-63 [待核](g2_pending.md)|光2无2变幻飞断或苍雷。离场分两次可选，分别从己方手牌或墓地将飞断、苍雷放置进战区。无石徽。|[M2 / M3 对照 · events](../../tests/g2_review/reprint_m23.gd)|
|[G2-105](../../deliverables/G2逐卡检验/index.html#G2-105)|真破苍★雷|光2无3变幻苍雷。起动一次对未受伤战魂造成其防御力减一的神圣伤害，若受伤则本回合免六费以下卡牌效果。自身战斗伤害不能防止。|[攻防变更、神圣与火焰实伤、免疫、防守例外及代受](../../tests/g2_review/silo.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-105)|
|[G2-106](../../deliverables/G2逐卡检验/index.html#G2-106)|超极飞❤断 [待核](g2_pending.md)|光2无3变幻飞断。起动一次移出与自身交战的敌战魂。己方超圣骸战魂造成伤害或敌牌伤及己玩家，可展示手中一张圣骸，将此卡从手牌入战区。|[交战双方、改选、手牌展示、实伤和代受](../../tests/g2_review/relics.gd)、[专项点击 3 组](../../deliverables/八包逐卡复测/index.html#G2-106)|
|[G2-107](../../deliverables/G2逐卡检验/index.html#G2-107)|菲莎 · M3-58|敌方战魂及载具能攻击则必须攻击。自身受伤时，己方一张战魂本回合免疫敌方卡牌效果。|[M2 / M3 对照 · attack](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)|
|[G2-108](../../deliverables/G2逐卡检验/index.html#G2-108)|机狂—戈登 · M2-46 [待核](g2_pending.md)|光1从手牌舍弃此卡，回收己墓一张机械卡牌。|[按本号实测边界](../../tests/g2_review/boundaries.gd)|
|[G2-109](../../deliverables/G2逐卡检验/index.html#G2-109)|萨卡 · M1-149|光1无1变幻萨卡。起动一次自身移为石，再把己方一张原圣骸石移至战区。免敌方战魂效果。|[指定圣骸石、原位与换位、同名、乘员及免疫](../../tests/g2_review/pilots.gd)、[M1 对照 · relics](../../tests/g2_review/reprint_m1.py)|
|[G2-110](../../deliverables/G2逐卡检验/index.html#G2-110)|异端学者—伊娃 · M1-83|进场且己方石少时可从卡组取一张圣骸战魂做石，洗牌。|[M1 对照 · entry](../../tests/g2_review/reprint_m1.py)、[M1 对照 · relics](../../tests/g2_review/reprint_m1.py)|
|[G2-111](../../deliverables/G2逐卡检验/index.html#G2-111)|星目·凛 · M3-61|两种起动各一次。把己方一张原反抗军石移至战区，或使己方战魂本回合获突袭、防守、进击和魔法抗性3。|[按本号实测边界](../../tests/g2_review/boundaries.gd)|
|[G2-112](../../deliverables/G2逐卡检验/index.html#G2-112)|神落 · M3-62|造成伤害必移出敌方顶一，若为战魂可给场上战魂7点黑暗伤害。|[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)|
|[G2-113](../../deliverables/G2逐卡检验/index.html#G2-113)|超·神落（灭寂救世模式） [待核](g2_pending.md)|己方神落因己方卡牌效果以外离场，可从额外入战区。回合结束移出自身，破坏敌场一张卡牌。|[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[两版神落离场、来源控制者、额外放置与回合末](../../tests/g2_review/relics.gd)、[专项点击 3 组](../../deliverables/八包逐卡复测/index.html#G2-113)|
|[G2-114](../../deliverables/G2逐卡检验/index.html#G2-114)|业火 · M1-79|两种起动各一次。给一位玩家或敌场一张战魂2点物理伤害，或暂时移出自己并在回合结束再入战区。|[M1 对照 · relics](../../tests/g2_review/reprint_m1.py)|
|[G2-115](../../deliverables/G2逐卡检验/index.html#G2-115)|圣童—宙 · M2-47|进场可展示顶六，至多取两张神眷战魂入手并洗牌。起动一次放置手中神眷战魂，再使自身回手。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-116](../../deliverables/G2逐卡检验/index.html#G2-116)|菲尼斯 · M2-51|无2变幻菲尼斯。进场可找神键魔法入手并洗牌，自身免疫敌方战魂效果。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-117](../../deliverables/G2逐卡检验/index.html#G2-117)|执刃—阿尔法 · M2-52|进场可回收己墓一张神键魔法，然后抽一。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-118](../../deliverables/G2逐卡检验/index.html#G2-118)|执刃—罗尼亚 · M2-53|光2暗2变幻罗尼亚。进场可给一位玩家和场上一张战魂各造成场上魔法数值的神圣伤害。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-119](../../deliverables/G2逐卡检验/index.html#G2-119)|神眷遣使 · M2-50|进场可舍弃手中神键魔法，移出一张使用中三费以下战魂或魔法。|[M2 / M3 对照 · editions](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-120](../../deliverables/G2逐卡检验/index.html#G2-120)|神眷骑士长 · M2-48|进场可将手中神键魔法结界于自身，然后抽二。|[M2 / M3 对照 · binding](../../tests/g2_review/reprint_m23.gd)|
|[G2-121](../../deliverables/G2逐卡检验/index.html#G2-121)|不灭圣盾—奥尼修斯 · M1-73|己方所有战魂得到护盾2，自身护盾6另叠加2。|[M1 对照 · light](../../tests/g2_review/reprint_m1.py)|
|[G2-122](../../deliverables/G2逐卡检验/index.html#G2-122)|秩序威严—巴尼摩尔 · M1-71|进场可回收己墓一张秩序魔法。自身造成的伤害不能防止。|[不可防止的适用范围](../../tests/g2_review/prevention.gd)、[M1 对照 · entry](../../tests/g2_review/reprint_m1.py)、[M1 对照 · light](../../tests/g2_review/reprint_m1.py)|
|[G2-123](../../deliverables/G2逐卡检验/index.html#G2-123)|拂晓之星—鲁西菲尔德 · M1-74|己方战魂防止伤害时抽二。己方所有战魂免疫敌方魔法效果。|[M1 对照 · light](../../tests/g2_review/reprint_m1.py)|
|[G2-124](../../deliverables/G2逐卡检验/index.html#G2-124)|极光之扉—奥兰斯 · M3-64|起动一次移出己场所有卡，回合结束从己方移出区任取虚华战魂入战区。|[按本号实测边界](../../tests/g2_review/boundaries.gd)|
|[G2-125](../../deliverables/G2逐卡检验/index.html#G2-125)|真理太阳—塔尔纳西亚 · M3-115|己回合开始给敌玩家及敌战魂、载具各7点神圣伤害。造成神圣伤害时自身本回合失去全部效果。|[回合开始触发、神圣伤害、免疫、失效及护盾](../../tests/g2_review/editions.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-125)|
|[G2-126](../../deliverables/G2逐卡检验/index.html#G2-126)|智慧灵匣—圣菲利亚 · M2-56|每张魔法送墓可给战魂或玩家2点神圣伤害。与自身交战的战魂本回合失去效果。|[M2 / M3 对照 · declaration](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · strip](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · copied_triggers](../../tests/g2_review/reprint_m23.gd)|
|[G2-127](../../deliverables/G2逐卡检验/index.html#G2-127)|残酷天使 · M2-54 [待核](g2_pending.md)|起动一次破坏己场一张战魂，按该战魂护盾数量给一位玩家神圣伤害。|[按本号实测边界](../../tests/g2_review/boundaries.gd)|
|[G2-128](../../deliverables/G2逐卡检验/index.html#G2-128)|实习女武神—密丝特 · M3-59|自身回手可从己墓放置一张瓦尔基莉战魂入战区。|[M2 / M3 对照 · events](../../tests/g2_review/reprint_m23.gd)|
|[G2-129](../../deliverables/G2逐卡检验/index.html#G2-129)|受祝福之王子—霍吉尔 · M3-60|被破坏时可令敌防守区一张卡回底。|[M2 / M3 对照 · events](../../tests/g2_review/reprint_m23.gd)|
|[G2-130](../../deliverables/G2逐卡检验/index.html#G2-130)|艾莉嘉·亚特拉斯 · M1-64|进场可回收己墓一张卡牌。|[M1 对照 · entry](../../tests/g2_review/reprint_m1.py)、[M1 对照 · wind](../../tests/g2_review/reprint_m1.py)|
|[G2-131](../../deliverables/G2逐卡检验/index.html#G2-131)|F·R—约兰达|F·R唯一。免疫卡牌效果，由己玩家承受其全部伤害。无3起动一次放置手中一张幻典战灵入己战区。|[手牌隐藏选择、乘员、战斗伤害、属性费用、顶十检索与实卡变幻](../../tests/g2_review/fantasy.gd)、[专项点击 3 组](../../deliverables/八包逐卡复测/index.html#G2-131)|
|[G2-132](../../deliverables/G2逐卡检验/index.html#G2-132)|天启四骑士—瘟疫|光2，每回合结束给敌玩家2点黑暗伤害。敌玩家不能受魔法治疗。|[羔羊、七封印、墓地规则、起动及触发、失效和判负](../../tests/g2_review/seals.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-132)|
|[G2-133](../../deliverables/G2逐卡检验/index.html#G2-133)|天启四骑士—战争|光2突袭及光2进击，先攻独立。敌场无五费以上卡时不能造成伤害，自身免疫己方卡牌效果。|[羔羊、七封印、墓地规则、起动及触发、失效和判负](../../tests/g2_review/seals.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-133)|
|[G2-134](../../deliverables/G2逐卡检验/index.html#G2-134)|天启四骑士—饥荒|光2，敌方每张原四费以上卡从卡组或墓地进法力区，破坏场上一张卡。光2，自身因己方牌效果以外离场，敌玩家自选舍弃至余四张。|[置石来源、场上对象、每张触发与离场弃至四张](../../tests/g2_review/famine.gd)、[专项点击 3 组](../../deliverables/八包逐卡复测/index.html#G2-134)|
|[G2-135](../../deliverables/G2逐卡检验/index.html#G2-135)|天启四骑士—死亡|光2，造成战斗伤害时可破坏敌场任意张战魂，所选无属性法力费用总和不超过五。|[手牌隐藏选择、乘员、战斗伤害、属性费用、顶十检索与实卡变幻](../../tests/g2_review/fantasy.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-135)|
|[G2-136](../../deliverables/G2逐卡检验/index.html#G2-136)|黄道卫士—波里克斯 · M2-66|无3变幻黄道卫士。水1起动一次移出自身，再移出一张敌场五费以下战魂。|[按本号实测边界](../../tests/g2_review/boundaries.gd)|
|[G2-137](../../deliverables/G2逐卡检验/index.html#G2-137)|蛮牙狼王—康拉德 · M1-85|暗2无3变幻蛮牙狼王。己墓每张蛮牙战魂减手中此卡暗1。进场可破坏一张魔法或阵型。|[M1 对照 · dark](../../tests/g2_review/reprint_m1.py)|
|[G2-138](../../deliverables/G2逐卡检验/index.html#G2-138)|蛮牙狼王—康拉德（不灭狂怒） · M1-86|暗2无3变幻蛮牙狼王。战斗伤害触发给全体敌战魂各3点物理伤害。进场可由己墓放置狼血沸腾。|[M1 对照 · dark](../../tests/g2_review/reprint_m1.py)|
|[G2-139](../../deliverables/G2逐卡检验/index.html#G2-139)|沉寂噬咬 · M1-90|暗1无1变幻蛮牙。军团50，再生2，瞬间突袭。|[M1 对照 · dark](../../tests/g2_review/reprint_m1.py)|
|[G2-140](../../deliverables/G2逐卡检验/index.html#G2-140)|集骨屠夫 · M1-89|自身破坏战魂时放两个+1/+1指示物。|[M1 对照 · counters](../../tests/g2_review/reprint_m1.py)、[M1 对照 · dark](../../tests/g2_review/reprint_m1.py)|
|[G2-141](../../deliverables/G2逐卡检验/index.html#G2-141)|蛮牙狂暴者 · M2-57|暗2无2变幻沉寂噬咬。战斗伤害触发可看顶四，取一张蛮牙展示入手，其余任意顺序回顶。|[原印触发数量、起动、攻防或特征](../../tests/g2_review/print_rules.gd)、[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · editions](../../tests/g2_review/reprint_m23.gd)|
|[G2-142](../../deliverables/G2逐卡检验/index.html#G2-142)|潜藏烈爪|暗1无1变幻烈爪。仅因变幻进场抽一。|[变幻后抽牌及战位实例](../../tests/g2_review/context.gd)、[手牌隐藏选择、乘员、战斗伤害、属性费用、顶十检索与实卡变幻](../../tests/g2_review/fantasy.gd)、[M1 对照 · dark](../../tests/g2_review/reprint_m1.py)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-142)|
|[G2-143](../../deliverables/G2逐卡检验/index.html#G2-143)|星月猎人—美娜 · M1-87|暗2无2变幻美娜。进场可从己墓取一张结界魔法结界于自身。|[M1 对照 · enchants](../../tests/g2_review/reprint_m1.py)|
|[G2-144](../../deliverables/G2逐卡检验/index.html#G2-144)|星月猎人—美娜（聆夜银光） · M1-88|暗2无2变幻美娜。交战战魂本回合失去战斗修正，组群破坏战魂时可给战魂2点物理伤害。|[M1 对照 · counters](../../tests/g2_review/reprint_m1.py)、[M1 对照 · dark](../../tests/g2_review/reprint_m1.py)|
|[G2-145](../../deliverables/G2逐卡检验/index.html#G2-145)|银鬃狼王—柏拉图斯 · M3-74|进场可从己卡组舍弃至多三张结界魔法再洗牌。起动三次，将己墓或场上一张灵魂魔法结界于己场战魂。|[M2 / M3 对照 · binding](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-146](../../deliverables/G2逐卡检验/index.html#G2-146)|苏格拉提 · M2-58|己方每有一张灵魂魔法进场可抽一，每回合至多触发两次。|[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)|
|[G2-147](../../deliverables/G2逐卡检验/index.html#G2-147)|噬魂死神—阿莫比斯 · M2-59|暗2无3从手牌入战区，再将己场或墓地共两张灵魂魔法结界于自身。无结界卡时自毁。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · binding](../../tests/g2_review/reprint_m23.gd)|
|[G2-148](../../deliverables/G2逐卡检验/index.html#G2-148)|灰白占卜师 · M1-95|进场可看顶四，取一张吸血鬼战魂展示入手，其余任意顺序回顶。|[M1 对照 · dark](../../tests/g2_review/reprint_m1.py)|
|[G2-149](../../deliverables/G2逐卡检验/index.html#G2-149)|血影黑骑士 · M1-94|进场可给场上一张战魂一个血红指示物。|[M1 对照 · counters](../../tests/g2_review/reprint_m1.py)、[M1 对照 · dark](../../tests/g2_review/reprint_m1.py)|
|[G2-150](../../deliverables/G2逐卡检验/index.html#G2-150)|永夜星辉—罗尼亚 · M1-93|光2暗2变幻罗尼亚。进场可对一位玩家造成己场战魂数值的黑暗伤害，伤及玩家时治疗己方等量伤害。|[属性费与变幻或 X 的边界](../../tests/g2_review/print_rules.gd)、[M1 对照 · dark](../../tests/g2_review/reprint_m1.py)|
|[G2-151](../../deliverables/G2逐卡检验/index.html#G2-151)|乐怒嘶喊—庞克|暗2无2由额外和己墓至少两张异名四费以下灰瞳战魂一同入战区。己场吸血鬼战魂免敌方自动式和触发式效果。|[免疫类别、控制者和时段](../../tests/g2_review/scope.gd)、[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[墓地异名灰瞳共同进场及吸血鬼免疫](../../tests/g2_review/extra.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-151)|
|[G2-152](../../deliverables/G2逐卡检验/index.html#G2-152)|冰冷动脉—黑心 · M2-70|进场可放置己墓一张四费以下灰瞳战魂入战区。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-153](../../deliverables/G2逐卡检验/index.html#G2-153)|暴躁心律—颅 · M2-67 [待核](g2_pending.md)|己方每有一张魔法送墓可弃敌方顶二。伤及玩家治疗己玩家等量伤害。|[玩家实伤与强制治疗](../../tests/g2_review/editions.gd)、[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · copied_triggers](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-153)|
|[G2-154](../../deliverables/G2逐卡检验/index.html#G2-154)|急促指尖—锐舞 · M2-69|己方摇滚魔法送墓可看顶六，取一张摇滚魔法展示入手，洗牌。|[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-155](../../deliverables/G2逐卡检验/index.html#G2-155)|静默呼吸—硬核 · M2-68|进场可使己方场上一张吸血鬼战魂回手，再使自身本回合+2/+2。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-156](../../deliverables/G2逐卡检验/index.html#G2-156)|虚空领主—玛蒙 · M2-65|暗2无3移出己方三张战魂，由手牌入战区。每张移出游戏的卡牌令自身+1/+1。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)|
|[G2-157](../../deliverables/G2逐卡检验/index.html#G2-157)|生命屠夫—马尔巴斯 · M2-64|暗2无2移出己墓两张幽冥战魂，由手牌入战区。进场可移出任一卡组顶三张。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-158](../../deliverables/G2逐卡检验/index.html#G2-158)|灵魂猎手—西迪 · M2-63|暗2无2移出己墓两张混乱魔法，由手牌入战区。进场可移出己方顶二再抽一。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-159](../../deliverables/G2逐卡检验/index.html#G2-159)|伤痛浮屠—瓦沙克 · M3-68|暗1无2移出己场幽冥战魂，由手牌入战区。进场后敌玩家自行选择一张手牌移出。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-160](../../deliverables/G2逐卡检验/index.html#G2-160)|魔巫—诡袍 · M2-62|暗1，被移出游戏时可将己方一张已移出的混乱魔法收回手牌。|[M2 / M3 对照 · events](../../tests/g2_review/reprint_m23.gd)|
|[G2-161](../../deliverables/G2逐卡检验/index.html#G2-161)|黄金守卫—黄沙 · M3-69|进场可治疗己玩家，数值为己墓不朽者战魂数量的两倍。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-162](../../deliverables/G2逐卡检验/index.html#G2-162)|暗语战法师 · M3-70|在墓地时，己方在场战骸战魂+1/+1且免疫场上战魂效果。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)|
|[G2-163](../../deliverables/G2逐卡检验/index.html#G2-163)|无头骑士 · M3-71|暗1，由卡牌效果进场时可破坏一张敌方战魂。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-164](../../deliverables/G2逐卡检验/index.html#G2-164)|战骸龙领主 · M3-72|暗2，由卡牌效果进场时可从己墓放置一张暗属性战骸或龙战魂入战区。|[M2 / M3 对照 · entry](../../tests/g2_review/reprint_m23.gd)|
|[G2-165](../../deliverables/G2逐卡检验/index.html#G2-165)|梦境刺客—艾伦 · M3-73|暗1无2变幻艾伦。暗1无1，被移出游戏时可入己方战区，再给敌方一张战魂或载具3点黑暗伤害。|[M2 / M3 对照 · events](../../tests/g2_review/reprint_m23.gd)|
|[G2-166](../../deliverables/G2逐卡检验/index.html#G2-166)|炎狱火海 · M1-100|圣域持续。己方每张赤炎卡从场上送墓，可给一位玩家1点火焰伤害并抽一。|[圣域在场限制与置石对照](../../tests/g2_review/sanctuary.gd)、[M1 对照 · field](../../tests/g2_review/reprint_m1.py)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-166)|
|[G2-167](../../deliverables/G2逐卡检验/index.html#G2-167)|复燃 · M1-101|放置己墓费用等于X的燧族卡入战区，再对场上一张战魂造成X点火焰伤害。|[属性费与变幻或 X 的边界](../../tests/g2_review/print_rules.gd)、[M1 对照 · summon](../../tests/g2_review/reprint_m1.py)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-167)|
|[G2-168](../../deliverables/G2逐卡检验/index.html#G2-168)|龙骨枪 · M2-76|结界于己方龙人或豪杰战魂，组群+2/+2并有先攻。对玩家造成战斗伤害时可破坏魔法再给敌玩家3点火焰伤害。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)|
|[G2-169](../../deliverables/G2逐卡检验/index.html#G2-169)|龙鳞铠 · M3-76|结界于己方龙人或豪杰战魂，组群获得再生2。场上送墓可回手。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-170](../../deliverables/G2逐卡检验/index.html#G2-170)|烈焰镇魂曲 · M2-74|移出双方墓地的全部卡牌。|[M2 / M3 对照 · batches](../../tests/g2_review/reprint_m23.gd)|
|[G2-171](../../deliverables/G2逐卡检验/index.html#G2-171)|暴怒龙卷 · M2-75|己场一张火魔法回手，再给战魂3点火焰伤害。由此破坏的战魂移出。|[M2 / M3 对照 · removal](../../tests/g2_review/reprint_m23.gd)|
|[G2-172](../../deliverables/G2逐卡检验/index.html#G2-172)|冰魄焰玉·点钢龙骨枪|无4移出己墓水、火玄兵魔法各一张，从额外结界于己方龙人或豪杰战魂。组群+6/+6、先攻和进击，免三至六费战魂及魔法的非特殊能力效果。|[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[宿主、组群、实伤、魔法费用、额外构筑或检视](../../tests/g2_review/enchants.gd)、[专项点击 3 组](../../deliverables/八包逐卡复测/index.html#G2-172)|
|[G2-173](../../deliverables/G2逐卡检验/index.html#G2-173)|断水鳍锋 · M1-111|己场一张海底人载具回手，再给战魂或载具4点物理伤害。|[M1 对照 · quick](../../tests/g2_review/reprint_m1.py)|
|[G2-174](../../deliverables/G2逐卡检验/index.html#G2-174)|共振声波 · M2-80|己场有海底人载具才可使用。敌场一张战魂或载具本回合失去全部效果及战斗修正，再抽一。|[M2 / M3 对照 · strip](../../tests/g2_review/reprint_m23.gd)|
|[G2-175](../../deliverables/G2逐卡检验/index.html#G2-175)|海流操控 · M1-110|己场有海底人载具时使用，使场上一张战魂或载具回手，再抽一。|[M1 对照 · quick](../../tests/g2_review/reprint_m1.py)|
|[G2-176](../../deliverables/G2逐卡检验/index.html#G2-176)|深潜 · M1-109|己场一张海底人载具本回合不能成为攻击对象，并抽一。本版底边有童话。|[M1 对照 · quick](../../tests/g2_review/reprint_m1.py)|
|[G2-177](../../deliverables/G2逐卡检验/index.html#G2-177)|鬼雾 · M1-107|把己墓一张鲨齿战魂结界于己场载具，再抽一。|[M1 对照 · summon](../../tests/g2_review/reprint_m1.py)|
|[G2-178](../../deliverables/G2逐卡检验/index.html#G2-178)|黑潮 · M1-108|检视顶五，取任意张黑潮卡展示入手，再洗牌。|[M1 对照 · summon](../../tests/g2_review/reprint_m1.py)|
|[G2-179](../../deliverables/G2逐卡检验/index.html#G2-179)|惊栗漩涡 · M2-82|放置己墓一张黑潮载具进战区，再把己墓一张黑潮战魂结界于该载具。|[M2 / M3 对照 · summon](../../tests/g2_review/reprint_m23.gd)|
|[G2-180](../../deliverables/G2逐卡检验/index.html#G2-180)|深渊 · M3-83|舍弃手中一张黑潮，移出场上一张战魂或载具并抽一。|[M2 / M3 对照 · removal](../../tests/g2_review/reprint_m23.gd)|
|[G2-181](../../deliverables/G2逐卡检验/index.html#G2-181)|铁壳 · M2-81|结界于己方黑潮载具使其+0/+2。进场可展示顶三，取一张黑潮战魂结界于己方载具，其余舍弃。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · inspect](../../tests/g2_review/reprint_m23.gd)|
|[G2-182](../../deliverables/G2逐卡检验/index.html#G2-182)|星界脉搏|结界于己场战魂。破坏时检视顶十二，取至多两张名称含黄道卫士的战魂展示入手，洗牌。|[宿主、组群、实伤、魔法费用、额外构筑或检视](../../tests/g2_review/enchants.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-182)|
|[G2-183](../../deliverables/G2逐卡检验/index.html#G2-183)|冰魄表里剑|结界于己方龙人或豪杰战魂，组群得到进击且己回合可额外攻击一次。|[宿主、组群、实伤、魔法费用、额外构筑或检视](../../tests/g2_review/enchants.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-183)|
|[G2-184](../../deliverables/G2逐卡检验/index.html#G2-184)|激流术—踏浪履 · M2-77|移出己方一张战魂，然后在回合结束时放回己方战区。官网调整明确不触发其他效果。|[M2 / M3 对照 · delay](../../tests/g2_review/reprint_m23.gd)|
|[G2-185](../../deliverables/G2逐卡检验/index.html#G2-185)|激流术—穿石镞 · M3-80|给一张战魂2点冰霜伤害，再防止一张战魂本回合将受到的2点伤害。|[M2 / M3 对照 · protection](../../tests/g2_review/reprint_m23.gd)|
|[G2-186](../../deliverables/G2逐卡检验/index.html#G2-186)|激流术·天霜龙啸|由己墓移出三张玄术魔法，从额外入己魔法区。起动一次给敌方战魂3点冰霜伤害，受伤者失去突袭。|[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[宿主、组群、实伤、魔法费用、额外构筑或检视](../../tests/g2_review/enchants.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-186)|
|[G2-187](../../deliverables/G2逐卡检验/index.html#G2-187)|魔导射击·冰澈弹 · M1-103|给敌方玩家2点冰霜伤害，本回合禁止该玩家使用魔法。|[M1 对照 · quick](../../tests/g2_review/reprint_m1.py)|
|[G2-188](../../deliverables/G2逐卡检验/index.html#G2-188)|星夜宁静 · M1-104|场上结界魔法破坏时抽一。|[M1 对照 · enchants](../../tests/g2_review/reprint_m1.py)|
|[G2-189](../../deliverables/G2逐卡检验/index.html#G2-189)|冲击准备 · M3-82|作灵石起动一次，己方一张结界于载具的战魂本回合+3/+3。|[M2 / M3 对照 · continuous](../../tests/g2_review/reprint_m23.gd)|
|[G2-190](../../deliverables/G2逐卡检验/index.html#G2-190)|涤石指环 · M3-81|结界于己方龙人或豪杰战魂，组群免疫敌方触发式和规则式效果。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)|
|[G2-191](../../deliverables/G2逐卡检验/index.html#G2-191)|万物归元阵 · M2-79|水1火1，因卡牌效果舍弃时可放置进魔法区。全敌战魂失去防守、先攻和飞翔。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · continuous](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-192](../../deliverables/G2逐卡检验/index.html#G2-192)|真空震裂 · M1-113|把对方场上一张战魂移回卡组顶，不能选己方。|[M1 对照 · quick](../../tests/g2_review/reprint_m1.py)|
|[G2-193](../../deliverables/G2逐卡检验/index.html#G2-193)|屠魔圣剑—哈柏 · M2-83 [待核](g2_pending.md)|结界于己方战士或飞马战魂，+2/+2和先攻。进场将己卡组底一张加入手牌。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)|
|[G2-194](../../deliverables/G2逐卡检验/index.html#G2-194)|彩虹庇护 · M2-87|己方使用中魔法免疫敌方卡牌效果。风1，因敌卡效果送墓可令场上一张卡回底。|[M2 / M3 对照 · continuous](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-195](../../deliverables/G2逐卡检验/index.html#G2-195)|轮回之约定 · M3-88|移出己墓一张战魂，再从己墓把一张能与其成立专用的战魂入战区。|[M2 / M3 对照 · summon](../../tests/g2_review/reprint_m23.gd)|
|[G2-196](../../deliverables/G2逐卡检验/index.html#G2-196)|契约之剑 · M3-89|看顶五取一张具有灵魂武装的战魂展示入手，其余任意顺序回底。|[M2 / M3 对照 · inspect](../../tests/g2_review/reprint_m23.gd)|
|[G2-197](../../deliverables/G2逐卡检验/index.html#G2-197)|凶暴锁杀|看顶六取一张虚华或空暝展示入手，其余任意回底。敌方一张战斗中战魂回底，本回合同名卡不能入敌战区。|[入链前公开指定，结算时才检视，未满六张及无候选](../../tests/g2_review/order.gd)、[战斗双方、失去对象、改选、同名封锁和场内移动](../../tests/g2_review/order.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-197)|
|[G2-198](../../deliverables/G2逐卡检验/index.html#G2-198)|朽玉净化|看顶六取一张虚华或空暝展示入手，其余任意回底。把敌法力区一张具有灵石的卡和敌墓一张卡替换。|[入链前公开指定，结算时才检视，未满六张及无候选](../../tests/g2_review/order.gd)、[石标注、异名、原主、同位换石、改色及灵石进场](../../tests/g2_review/order.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-198)|
|[G2-199](../../deliverables/G2逐卡检验/index.html#G2-199)|荣耀战场 · M2-113|圣域。己方战士战魂+0/+1，敌战魂每破坏一张可给己方战士战魂一个+2/+2指示物。|[圣域在场限制与置石对照](../../tests/g2_review/sanctuary.gd)、[M2 / M3 对照 · continuous](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · events](../../tests/g2_review/reprint_m23.gd)|
|[G2-200](../../deliverables/G2逐卡检验/index.html#G2-200)|末地虫巢|圣域。禁构筑特定费用不超过一的魔法。地2无2起动五次，原四费以下沙怒石移至战区再补顶一为石，敌场有六费以上卡则免起动法力。|[地二检索、甲系回底、圣域限制与沙怒移区](../../tests/g2_review/sand.gd)、[圣域在场限制与置石对照](../../tests/g2_review/sanctuary.gd)、[使用中及在场的敌方对象过滤](../../tests/g2_review/sanctuary.gd)、[专项点击 4 组](../../deliverables/八包逐卡复测/index.html#G2-200)|
|[G2-201](../../deliverables/G2逐卡检验/index.html#G2-201)|安宁树海 · M2-91|自身免疫战魂效果。墓地内全部卡牌失去效果。|[M2 / M3 对照 · continuous](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · events](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-202](../../deliverables/G2逐卡检验/index.html#G2-202)|焕发 · M1-127|地2，灵石起动一次自毁并从己卡组取一张战魂或载具做石，再洗牌。|[M1 对照 · field](../../tests/g2_review/reprint_m1.py)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-202)|
|[G2-203](../../deliverables/G2逐卡检验/index.html#G2-203)|尖刺藤蔓 · M1-125|场上及回合唯一。对方回合己方木灵战魂受战斗伤害时，可对一位玩家造成等于该战魂防御力的自然伤害。|[M1 对照 · field](../../tests/g2_review/reprint_m1.py)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-203)|
|[G2-204](../../deliverables/G2逐卡检验/index.html#G2-204)|禁锢根须 · M1-126|结界于场上一张战魂，令其不能攻击且+0/+3。|[M1 对照 · enchants](../../tests/g2_review/reprint_m1.py)|
|[G2-205](../../deliverables/G2逐卡检验/index.html#G2-205)|神恩之地 · M2-92|己方木灵战魂从场上送墓时，可展示顶五，取一张魔法入手，再洗牌。|[M2 / M3 对照 · continuous](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-206](../../deliverables/G2逐卡检验/index.html#G2-206)|潜地 · M1-123|己方战区一张甲系卡移至法力区，回合结束回手并抽一。|[M1 对照 · ground](../../tests/g2_review/reprint_m1.py)|
|[G2-207](../../deliverables/G2逐卡检验/index.html#G2-207)|沙怒 · M1-124|手中一张甲系与己方一石替换，再移动场上战魂战区并抽一。|[M1 对照 · ground](../../tests/g2_review/reprint_m1.py)|
|[G2-208](../../deliverables/G2逐卡检验/index.html#G2-208)|拟石态 · M2-88|己方无石时才能使用，将己墓至多三张战魂放置进法力区。|[M2 / M3 对照 · batches](../../tests/g2_review/reprint_m23.gd)|
|[G2-209](../../deliverables/G2逐卡检验/index.html#G2-209)|被深埋的力量 · M1-132|己方一张原反抗军石回手，再抽二并将一张手牌放入法力区。|[M1 对照 · ground](../../tests/g2_review/reprint_m1.py)|
|[G2-210](../../deliverables/G2逐卡检验/index.html#G2-210)|一个都不能少！！！ · M2-99|回合唯一。己场全体反抗军战魂本回合攻防各加己场反抗军战魂数。|[M2 / M3 对照 · hands](../../tests/g2_review/reprint_m23.gd)|
|[G2-211](../../deliverables/G2逐卡检验/index.html#G2-211)|神键—矛 · M2-94|结界于己方神眷战魂，+1/+1和突袭。场上送墓抽一。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-212](../../deliverables/G2逐卡检验/index.html#G2-212)|神键—铳 · M2-95|结界于己方神眷战魂，+1/+1和进击。场上送墓可给一张战魂2点神圣伤害。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-213](../../deliverables/G2逐卡检验/index.html#G2-213)|神键—盾 · M2-93|结界于己方神眷战魂，+1/+1和防守。场上送墓治疗己玩家3点。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · removal](../../tests/g2_review/reprint_m23.gd)|
|[G2-214](../../deliverables/G2逐卡检验/index.html#G2-214)|神键—羽 · M3-95|结界于己方神眷战魂，+1/+1和飞翔。场上送墓可令敌方战区一张四费以下卡回底。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-215](../../deliverables/G2逐卡检验/index.html#G2-215)|神键超载—破 · M2-96|己场和己墓合计X张神键魔法回手，再给场上一张战魂X点神圣伤害。|[M2 / M3 对照 · batches](../../tests/g2_review/reprint_m23.gd)|
|[G2-216](../../deliverables/G2逐卡检验/index.html#G2-216)|邪说消除 · M1-130|看顶六取一张虚华展示入手，其余任意回底。破坏一张使用中魔法。|[M1 对照 · order](../../tests/g2_review/reprint_m1.py)|
|[G2-217](../../deliverables/G2逐卡检验/index.html#G2-217)|异端抹杀 · M1-129|看顶六取一张虚华展示入手，其余任意回底。破坏一张使用中且不超过四费的战魂。|[M1 对照 · order](../../tests/g2_review/reprint_m1.py)|
|[G2-218](../../deliverables/G2逐卡检验/index.html#G2-218)|罪害裁决 · M2-97|看顶六取一张虚华展示入手，其余任意回底。将一张战斗中的战魂或载具移回手牌。|[M2 / M3 对照 · declaration](../../tests/g2_review/reprint_m23.gd)|
|[G2-219](../../deliverables/G2逐卡检验/index.html#G2-219)|虚幻的现世 · M3-96|以结算时手牌数为准，至少两张抽一，否则抽二。无石徽。|[M2 / M3 对照 · hands](../../tests/g2_review/reprint_m23.gd)|
|[G2-220](../../deliverables/G2逐卡检验/index.html#G2-220)|雪夜作战计划 · M3-98|起动一次给己场机械战魂本回合先攻与进击。己墓机械战魂不能被敌方卡牌效果移动。|[M2 / M3 对照 · continuous](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-221](../../deliverables/G2逐卡检验/index.html#G2-221)|英灵殿 · M2-112|圣域。己场英灵战魂+1/+0，从场上送墓时可放置一张手中瓦尔基莉战魂入战区，再抽一。|[圣域在场限制与置石对照](../../tests/g2_review/sanctuary.gd)、[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · continuous](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-222](../../deliverables/G2逐卡检验/index.html#G2-222)|神剑·创世 · M2-100|结界于己方英灵或瓦尔基莉战魂，+2/+2并有进击。光2，自身被舍弃或移出游戏时可回手。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · events](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · grave](../../tests/g2_review/reprint_m23.gd)|
|[G2-223](../../deliverables/G2逐卡检验/index.html#G2-223)|时空传送器 · M1-128|进场移出己卡组全部卡，每次抽牌改为从己移出区选择一张加入手牌。|[M1 对照 · portal](../../tests/g2_review/reprint_m1.py)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-223)|
|[G2-224](../../deliverables/G2逐卡检验/index.html#G2-224)|约兰达·Fantasy Device!|魔法或灵石使用进场可看顶十，选择至多两张光属性幻典战灵展示入手，己方石少则至多四张。洗牌。构筑最多六张名称含Device的卡。|[手牌隐藏选择、乘员、战斗伤害、属性费用、顶十检索与实卡变幻](../../tests/g2_review/fantasy.gd)、[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-224)|
|[G2-225](../../deliverables/G2逐卡检验/index.html#G2-225)|启示录封印·Ⅰ·瘟疫|羔羊破坏时可使己墓瘟疫入战区。光2，封印在墓时己方瘟疫造成的黑暗伤害+1。|[羔羊、七封印、墓地规则、起动及触发、失效和判负](../../tests/g2_review/seals.gd)、[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-225)|
|[G2-226](../../deliverables/G2逐卡检验/index.html#G2-226)|启示录封印·Ⅱ·战争|羔羊破坏时可使己墓战争入战区。光2，封印在墓且己防守区有战争时，己玩家不会输掉。|[羔羊、七封印、墓地规则、起动及触发、失效和判负](../../tests/g2_review/seals.gd)、[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-226)|
|[G2-227](../../deliverables/G2逐卡检验/index.html#G2-227)|启示录封印·Ⅲ·饥荒|光2，羔羊破坏时可使己墓饥荒入战区，然后本回合禁止敌战魂和魔法从卡组或额外进场。|[区域限制及结算复核](../../tests/g2_review/zones.gd)、[羔羊、七封印、墓地规则、起动及触发、失效和判负](../../tests/g2_review/seals.gd)、[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-227)|
|[G2-228](../../deliverables/G2逐卡检验/index.html#G2-228)|启示录封印·Ⅳ·死亡|羔羊破坏时可使己墓死亡入战区，再破坏敌战区一张战魂，后者视为敌方卡牌效果。|[羔羊、七封印、墓地规则、起动及触发、失效和判负](../../tests/g2_review/seals.gd)、[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-228)|
|[G2-229](../../deliverables/G2逐卡检验/index.html#G2-229)|启示录封印·Ⅴ·殉道者之呼声|羔羊破坏时防止当前己场天启战魂本回合将受的全部伤害。光2，封印在墓时己方天启卡免敌方起动式和自动式效果。|[免疫类别、控制者和时段](../../tests/g2_review/scope.gd)、[羔羊、七封印、墓地规则、起动及触发、失效和判负](../../tests/g2_review/seals.gd)、[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-229)|
|[G2-230](../../deliverables/G2逐卡检验/index.html#G2-230)|启示录封印·Ⅵ·天地异变|光2无3，羔羊破坏时破坏敌场所有非光属性战魂。|[羔羊、七封印、墓地规则、起动及触发、失效和判负](../../tests/g2_review/seals.gd)、[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-230)|
|[G2-231](../../deliverables/G2逐卡检验/index.html#G2-231)|启示录封印·Ⅶ·天使号角|光3无4，羔羊破坏时治疗己玩家30，再将任意张敌场战魂移至己方战区。|[羔羊、七封印、墓地规则、起动及触发、失效和判负](../../tests/g2_review/seals.gd)、[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-231)|
|[G2-232](../../deliverables/G2逐卡检验/index.html#G2-232)|七角七眼羔羊|构筑至少九张天启四骑士战魂。无3从额外入魔法区。每回合开始从额外放至多两张启示录魔法。起动两次，每次破坏己魔法区一张魔法。|[圣域在场限制与置石对照](../../tests/g2_review/sanctuary.gd)、[羔羊、七封印、墓地规则、起动及触发、失效和判负](../../tests/g2_review/seals.gd)、[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-232)|
|[G2-233](../../deliverables/G2逐卡检验/index.html#G2-233)|黑雾诡计 · M3-99|舍弃手牌一张，破坏敌方战区一张武装或魔法。|[M2 / M3 对照 · removal](../../tests/g2_review/reprint_m23.gd)|
|[G2-234](../../deliverables/G2逐卡检验/index.html#G2-234)|魔剑—古尔达雷·血 · M3-104|暗2无3变幻古尔达雷，结界于己方逆行者战魂。暗3时+5/+5，造成战斗伤害可随机移出敌手牌一张。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)|
|[G2-235](../../deliverables/G2逐卡检验/index.html#G2-235)|黑灵咒 · M3-106|破坏敌场一张战魂，再从己墓放置一张无属性费用等于X的战骸战魂入战区。|[属性费与变幻或 X 的边界](../../tests/g2_review/print_rules.gd)、[M2 / M3 对照 · summon](../../tests/g2_review/reprint_m23.gd)|
|[G2-236](../../deliverables/G2逐卡检验/index.html#G2-236)|灵魂冲击 · M1-142|进场使场上战魂本回合+0/-1，再治疗己玩家3。手中迪亚比露战魂减暗1。己方迪亚比露战魂进场可移出己墓两暗卡，使此卡由场或墓回手。|[M1 对照 · field](../../tests/g2_review/reprint_m1.py)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-236)|
|[G2-237](../../deliverables/G2逐卡检验/index.html#G2-237)|碧眼凭依 · M2-103|结界于己方银鬃战魂，+1/+1。与该组群交战的战魂本回合失去全部战斗修正。|[M2 / M3 对照 · aura](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · strip](../../tests/g2_review/reprint_m23.gd)|
|[G2-238](../../deliverables/G2逐卡检验/index.html#G2-238)|灰瞳凭依 · M3-103|结界于己方银鬃战魂，所结界战魂对玩家造成战斗伤害时可治疗己玩家等量伤害。|[M2 / M3 对照 · combat](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · enchant](../../tests/g2_review/reprint_m23.gd)、[M2 / M3 对照 · removal](../../tests/g2_review/reprint_m23.gd)|
|[G2-239](../../deliverables/G2逐卡检验/index.html#G2-239)|惊骇咆哮 · M1-136|敌场所有战魂本回合攻防各减己方场上狼人战魂数。|[M1 对照 · order](../../tests/g2_review/reprint_m1.py)、[专项点击 1 组](../../deliverables/八包逐卡复测/index.html#G2-239)|
|[G2-240](../../deliverables/G2逐卡检验/index.html#G2-240)|祭魂召唤 · M2-104|回收己墓一张银鬃战魂。本版底边有混乱。|[M2 / M3 对照 · hands](../../tests/g2_review/reprint_m23.gd)|
|[G2-241](../../deliverables/G2逐卡检验/index.html#G2-241)|狼血沸腾 · M1-135|己玩家受伤时治疗2。己方蛮牙卡每破坏一张战魂抽一。|[M1 对照 · dark](../../tests/g2_review/reprint_m1.py)|
|[G2-242](../../deliverables/G2逐卡检验/index.html#G2-242)|魔毫铠 · M2-102|两种起动各一次。己方战魂本回合防御力加其再生数量，或本回合获得进击。|[M2 / M3 对照 · continuous](../../tests/g2_review/reprint_m23.gd)|
|[G2-243](../../deliverables/G2逐卡检验/index.html#G2-243)|野性呼唤 · M2-101|回合唯一。看顶十，任意张三费以下狼人战魂放置进战区，洗牌。|[M2 / M3 对照 · inspect](../../tests/g2_review/reprint_m23.gd)|
|[G2-244](../../deliverables/G2逐卡检验/index.html#G2-244)|盈月 · M1-137|起动一次展示顶一，若暗属性，己场狼人战魂本回合+2/+0，否则+0/+2。|[M1 对照 · field](../../tests/g2_review/reprint_m1.py)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-244)|
|[G2-245](../../deliverables/G2逐卡检验/index.html#G2-245)|鲜血拥抱 · M1-138|移除场上一个血红指示物，再移出一张魔法并抽一。|[M1 对照 · order](../../tests/g2_review/reprint_m1.py)|
|[G2-246](../../deliverables/G2逐卡检验/index.html#G2-246)|血族盟约 · M3-108|己玩家受到4点黑暗伤害，检索卡组一张吸血鬼卡展示入手，洗牌。|[M2 / M3 对照 · inspect](../../tests/g2_review/reprint_m23.gd)|
|[G2-247](../../deliverables/G2逐卡检验/index.html#G2-247)|Alive · M2-109|放置敌墓一张战魂进己方战区。|[M2 / M3 对照 · summon](../../tests/g2_review/reprint_m23.gd)|
|[G2-248](../../deliverables/G2逐卡检验/index.html#G2-248)|Endless · M2-110|敌方场上一张战魂本回合造成的战斗伤害，均由其控制者承受。|[M2 / M3 对照 · protection](../../tests/g2_review/reprint_m23.gd)|
|[G2-249](../../deliverables/G2逐卡检验/index.html#G2-249)|Moon Moves · M2-108|瞬间破坏场上一张战魂或魔法。|[M2 / M3 对照 · removal](../../tests/g2_review/reprint_m23.gd)|
|[G2-250](../../deliverables/G2逐卡检验/index.html#G2-250)|WAKE UP！ · M3-105|瞬间使场上战魂本回合+0/+6。|[M2 / M3 对照 · hands](../../tests/g2_review/reprint_m23.gd)|
|[G2-251](../../deliverables/G2逐卡检验/index.html#G2-251)|尸横遍野 · M3-101|看顶四，取一张幽冥战魂展示入手，其余任意回底。移出墓地中两张卡。|[M2 / M3 对照 · batches](../../tests/g2_review/reprint_m23.gd)|
|[G2-252](../../deliverables/G2逐卡检验/index.html#G2-252)|生灵涂炭 · M2-106|看顶四，取一张幽冥战魂展示入手，其余任意回底。移出场上一张战魂。|[M2 / M3 对照 · inspect](../../tests/g2_review/reprint_m23.gd)|
|[G2-253](../../deliverables/G2逐卡检验/index.html#G2-253)|虚空伏击 · M2-105|把己方一张已移出的幽冥战魂放置进己战区。|[M2 / M3 对照 · summon](../../tests/g2_review/reprint_m23.gd)|
|[G2-254](../../deliverables/G2逐卡检验/index.html#G2-254)|血流成河 · M2-107|看顶四，取一张幽冥战魂展示入手，其余任意回底。移出场上一张魔法。|[M2 / M3 对照 · inspect](../../tests/g2_review/reprint_m23.gd)|
|[G2-255](../../deliverables/G2逐卡检验/index.html#G2-255)|战神之风 · M2-111|回合唯一。手中一张防御力不超过四的战士或豪杰战魂入战区，再抽一。使用中免疫敌方卡牌效果。有无属性石徽。|[M2 / M3 对照 · summon](../../tests/g2_review/reprint_m23.gd)|
|[G2-256](../../deliverables/G2逐卡检验/index.html#G2-256)|星之海洋 · M2-116|两张五费以上水载具。瞬间。己方结界于载具的战魂免疫敌方战魂效果。|[M2 / M3 对照 · formation](../../tests/g2_review/reprint_m23.gd)、[专项点击 3 组](../../deliverables/八包逐卡复测/index.html#G2-256)|
|[G2-257](../../deliverables/G2逐卡检验/index.html#G2-257)|零距离射击 · M1-145 [待核](g2_pending.md)|攻击区一张防御力至少四的机械战魂，防守区一张机械兼远程战魂。己回合起动两次，移出自身对战魂造成不能防止的5点神圣伤害。|[五十张主卡组、额外和备牌构筑边界](../../tests/g2_review/construction.gd)、[M1 对照 · formations](../../tests/g2_review/reprint_m1.py)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-257)|
|[G2-258](../../deliverables/G2逐卡检验/index.html#G2-258)|钢铁优势 · M1-146|两张机械战魂。瞬间。己场机械战魂不能被敌战魂效果移动。|[M1 对照 · formations](../../tests/g2_review/reprint_m1.py)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-258)|
|[G2-259](../../deliverables/G2逐卡检验/index.html#G2-259)|热浪舞台 · M2-114|两张歌手战魂。瞬间。暗2，己方手中摇滚卡无需支付法力。自身不能被敌方卡牌效果破坏。|[M2 / M3 对照 · formation](../../tests/g2_review/reprint_m23.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-259)|
|[G2-260](../../deliverables/G2逐卡检验/index.html#G2-260)|翱翔之阵 · M1-144|三张飞马战魂。己场飞马战魂处于防守区也能攻击。|[M1 对照 · formations](../../tests/g2_review/reprint_m1.py)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-260)|
|[G2-261](../../deliverables/G2逐卡检验/index.html#G2-261)|人手补给 · M2-115|三张海盗卡牌。仅己回合可起动两次，每次抽一再舍弃己方一张手牌。|[M2 / M3 对照 · formation](../../tests/g2_review/reprint_m23.gd)、[专项点击 2 组](../../deliverables/八包逐卡复测/index.html#G2-261)|
