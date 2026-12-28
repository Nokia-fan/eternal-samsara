# 映界补充包的封绘与卡面依据

2026-12-26 核查。插画、包装排版与画面解读为数字项目创作。可考的系列名优先按旧官网、官方论坛与商品资料标示。缺乏可靠名称时保留编号或注明项目画题。历史资料见[包装资料](../cards/pack_history.md)和[故事来源索引](../worldview/lore_source_archive.md)。[《永恆之輪》产品条目](https://www.newton.com.tw/wiki/%E6%B0%B8%E6%81%86%E4%B9%8B%E8%BC%AA)仅用于寻找系列线索，人物、物件与小字逐项回看本地卡面。

当前包装图录登记 **60 张图**：46 个 `PackCatalog.gd` 主目录封绘（S5 保留为仅选览入口）、6 张 S7 六属性变体图和 8 张陈列盒图。46 个入口中包含 14 个 M 系列、2 个 G 项目画题、3 个 P、13 个 S、9 个经典系列、3 个黄金系列和 2 个主题选览。S7 六张分色图是插画/选览索引，不增加第 47 至 52 个抽包入口。图片和数字包装均为项目成品，历史资料只支撑具体商品名称、编号、已公布规格及能辨认的参考细节。

M1 采用[2011 年 6 月 28 日旧官网分类](https://web.archive.org/web/20110628231241/http://www.cncgcg.com:80/el/card/229377/edit)所列《新的世界》。M2 采用[第十一版官方论坛卡表](https://web.archive.org/web/20110715171141/http://www.eltcg.cn/showtopic-7573.aspx)所列《战云翻涌》。G1、G2 的项目画题分别取自 G1-03 的「柏骥（升龙）」和 G2-15 的「杀意怒帝」。项目跨系列包「幻典重骑」按「幻典战灵」关键词混抽，与 M9 仅按当期编号抽取的范围不同。

## 翻牌与查看原卡

按住包装顶部横向拖动，撕开的封边随手指抬起。松手确认拆封后，高光从撕口掠过，[发牌动画](../../scenes/PackDeal.gd)将牌背沿弧线依次送到五张或八张布局中的实际位置。弧线为顶部文字留出空间。提前点翻时先完成落位，减少动效时直接排好。

成功撕开后先登记收藏，再为本包建立[翻牌控件](../../scenes/PackRevealCard.gd)。每张先显示序号和牌背，缩图由隐藏图层接收。翻到一半才切换正反面。首次获得的卡显示「新」字标和一次斜向反光，重复卡显示当前持有张数。反光与稀有度无关，减少动效时直接展示。迟到的缩图只能填回所属牌位。点开已翻开的卡可逐张看本包原图，不透露尚未翻开的卡。取消滑动、取消点按、换包与退出均有单独的回归覆盖。

[包装图录](../../deliverables/画册/包装图录.html) · [M1 至 M14 包装一览](../../deliverables/M1至M14包装一览.png) · [八款陈列盒](../../deliverables/八款陈列盒.png) · [拆包实录，01:11 起](../../deliverables/动效预览.mp4)

[开包回归](../../tests/test_pack_art.gd) · [移动浏览器走查](../../tools/test_ui_web.py) · [生成、打包和动效验收](art_review.md)

## 从实卡到封绘

每行首张是货架上露出的实卡。详情页可逐张查看卡面、卡底小字与独立的画面解读，也可点「欣赏封绘」看完整的无字画。点按画面可在适应全图和两倍放大之间切换。滚轮、双指或 Page Up 与 Page Down 可在一倍至三点五倍之间调整，放大后可拖动或按方向键平移。点击暗色留白、返回按钮或按 Esc 关闭后，焦点回到原按钮。

| 展示名 | 封绘原图 | 作为绘图输入的实卡，按传入顺序 | 另作背景参考 |
|---|---|---|---|
| M1 新的世界 | [m1.png](art_sources/packs/m1.png) | M1-09、M1-100、M1-07、M1-10 | — |
| M2 战云翻涌 | [m2.png](art_sources/packs/m2.png) | M2-13、M2-66 | — |
| M8 星武装机 | [m8.png](art_sources/packs/m8.png) | M8-04、M8-06、M8-68 | M8-03 |
| M9 幻典战灵 | [m9.png](art_sources/packs/m9.png) | M9-19、M9-79、M9-81、M9-78 | M9-17、M9-18 |
| M10 元气幻兽 | [m10.png](art_sources/packs/m10.png) | M10-52、M10-96、M10-97 | V3.3 照片 |
| M11 英灵盛宴 | [m11.png](art_sources/packs/m11.png) | M11-14、M11-15 | M11-13 |
| M12 二重命运 | [m12.png](art_sources/packs/m12.png) | M12-18、M12-32 | V3.3 照片 |
| M13 震激鬼斗 | [m13.png](art_sources/packs/m13.png) | M13-52 | — |
| M14 补充包 | [m14.png](art_sources/packs/m14.png) | M14-31、M14-62、M14-77 | — |
| G1 柏骥升龙（项目） | [g1.png](art_sources/packs/g1.png) | G1-01、G1-03、G1-06 | — |
| G2 杀意怒帝（项目） | [g2.png](art_sources/packs/g2.png) | G2-15、G2-16、G2-10 | — |
| S12 迪亚比露 | [s12.png](art_sources/packs/s12.png) | S12-C02、S12-C05 | S12-C09、S12-C01 |
| 主题 · 幻典重骑 | [phantom.png](art_sources/packs/phantom.png) | M9-31、M9-27、M9-83、M9-24 | — |
| 主题 · 童话星辉 | [fable.png](art_sources/packs/fable.png) | M6-41、M6-99、M10-38、M10-36 | — |

### 选材与改稿

- **赤炎奴兽。** 旧版封面卡 M1-07 确属赤炎。定稿改用 M1-09 的长牙、裂纹前爪和迎面扑击，保留 M1-07 的火焰流星。火山出自 M1-100，M1-10 提供岩壳材质。把扑击移到熔岩裂隙，是对奴兽温驯传闻的反问。没有给它增加机械装甲。提示词写过下獠牙，定稿沿用原卡从上颌向下伸出的长牙。
- **双子宫。** 原封面卡 M2-52 执刃—阿尔法属于 M2。卡面和[神键资料](../worldview/alpha_sources.md)不足以把神键画成一把通用钥匙。新构图各取 M2-13 和 M2-66 的悬镜、臂环、衣料和石柱，让白金晨光与深蓝夜色汇在同一圆形光晕。背靠背是两张卡的并置，未补写两人的血缘或相遇。
- **天魁。** M8-03 星轮要挡下攻击，M8-04 天魁在他危急时出现。M8-06 明说鲲鹏是河图从《山海经》学习的空战形态。M8-68 的效果文字同时列出「星武拟态·鲲鹏」和「天魁」，插画展现白色光翼。定稿用 M8-04 的红甲、银色层肩和长枪，借 M8-06 双尾翼、M8-68 光翼画出截击瞬间。掌挡光束是画面解读，未据此增设能力。复看后补全了机械手指和远腿。
- **柏骥。** 原封面卡 G1-01 的金发、笑容、蓝衣、绛色围巾与竹简保留在黄底留白中。G1-03 给出升龙的形象，G1-06 的卡文可检索柏骥，小字点出墨痕。以墨痕过渡到龙首，表现变幻的可能。未把墨灵、升龙或另一名角色龙王辰轩认作同一对象。定稿修正了撑地的手。
- **李玄飞。** 旧封面 G2-10 既有掌火也有少年形象。新主体取 G2-15 的强怒神态、风中红发与高领，借 G2-16 的层甲、肩纹和暗色剪影。火光从手中照回眼睛是新构图。G2-15 点名腐败指针，没有证据把这段怒意归于火狐。G2-10 的「他」也没有据此指认。定稿修正了前景手甲。
- **封印。** 旧封面 S12-C01 的小字点明迪亚波罗附身，未见旧副标题「穿镜奇缘」依据。C02 的蓝裙、发带、黄花、紫色点心与 C05 的橙发、暗紫梦影同框，表现安宁表象下的封印。甜点投下的怪影是构图联想。C09 确认破坏魔神的卡名。M1-142 与 M9-64 只能说明游戏联动。未将封印比例写成确定年表。详情页明确 S12 也抽海格力斯和亚马逊，见[项目试玩牌组](../cards/s12/README.md)和[来源边界](../worldview/lore_source_archive.md)。
- **幻典战灵。** 旧封面 M8-29 诸葛静不在该主题的实际检索结果中。M9-24 的扑克牌、M9-27 的梅花 KING、M9-31 的金枪重骑和 M9-83 的阅读器，共同支持了这次改稿。阅读器表面的黑桃与骑士的梅花分别保留。骑兵冲出电路牌面是新绘的空间关系。用银色面甲、红披风、蜂巢纹取代缺少这组卡文支持的魔导书。
- **童话。** 旧封面 M11-01 小红帽在原主题内。定稿围绕 M6-41 的奔跑、礼帽、闪电表与单眼镜展开。M6-99 的小字直接提及三月兔，画中蝴蝶由此借用。M10-38 和 M10-36 都印有「童话」「国际象棋」，提供镜片、棋格及棋子。螺旋棋道为跨系列联想，未认定三月兔曾在故事里进入镜中世界。

### M9 至 M14 的商品和角色比对

官网存档里的商品照用来核对名称、封面大致色彩与人物。图像生成只传入本项目的实卡图。图小、边缘不清楚的部分按造型判断，以下新构图均为项目创作。

- [M9《幻典战灵》商品页](https://web.archive.org/web/20160515194715/http://el.cncgcg.com/product.php?id=3)。陈列盒正面可与 M9-17 莫怜、M9-19 贯索、M9-18 实验体 No.3102—莫怜的排列和配色互证。最初按女武神理解的草稿已弃用。竖版单取中央的贯索，辨识点为紫红甲、狭长白眼和金色长发。左上发锥来自 M9-79，左下成对黑色手铐来自 M9-78，楼群借 M9-81。手铐暗示莫怜的经历，画面没有再画一个人形。机体归属星武装机，未因本期名称而改归幻典战灵。两次修正金属手指。
- [M10《元气幻兽》商品页](https://web.archive.org/web/20160515225642/http://el.cncgcg.com/product.php?id=1)。陈列盒中的蓝顶袋可辨出红黑机体，结合双立角、肩刃、肩甲的红纹与横过腰际的黄绿刃，高度吻合 M10-52 地劫。背景夜灯借自本卡，斜红光取 M10-96，月与红瓣取 M10-97。把次元断层画成斜掠而过的碎光，修正握刃手。袋上未补入盒面人物，也未给可见的单刃定名。
- [M11《英灵盛宴》商品页](https://web.archive.org/web/20191215220538/http://el.cncgcg.com/product.php?id=2)。金日红甲的前鬼在左后，持鬼面双刃斧。弯月蓝甲的后鬼在右前，另持双环长杖。五芒星法印对应两卡小字，晴明只提供从属关系。修正前后手臂与武器的连接，保留原卡星空、线描和高反差金属明暗。
- [M12《二重命运》商品页](https://web.archive.org/web/20160515233502/http://el.cncgcg.com/product.php?id=7)。竖版选择盒面中央的卑弥呼，保留圆额饰、勾玉、红白袖口和日轮。按[二重命运官网专题](https://web.archive.org/web/20160515164716/http://el.cncgcg.com/background.php?act=details&id=5)的选择与平行世界立意，画成掌心一粒光衍生两股色带。金花和曲线借现在女神维尔丹蒂的画面，人物未出场。
- [M13《震激鬼斗》官网消息](https://web.archive.org/web/20160515225639/http://el.cncgcg.com/news.php?act=details&id=38)。M13-52 的吕布沿另一条命运线以亡灵重返战场。白发红眼、巨角兜鍪和黑紫甲区别于其他版本的吕布。坐骑只露出原卡一致的红眼、黑鬃和金属面甲，小字没有给出马名，暂不指认为赤兔。未将此段当作历史人物事迹。
- [M14 官网消息](https://web.archive.org/web/20160515223121/http://el.cncgcg.com/news.php?act=details&id=45)。可以确认期号及西游等题材，未据此认定独立副标题，页面保留「M14 补充包」。铁扇公主的紫发、金簪、黑花边红衣及圆窗依 M14-31，绿叶金边宝扇依 M14-62，窗中火山依 M14-77。把第一缕青白寒风与山火并置，未据此推断芭蕉洞的视野或方位。

### 官网专题补证

对照 [星武装机专题存档](https://web.archive.org/web/20160515192737/http://el.cncgcg.com/background.php?act=details&id=3)，轩辕星轮和诸葛静在天海市保护居民。卡包短句补上守城的动机。M8-03 的台词提供挡击意图，海面、机体与光翼依据上面的三张卡，未把这场截击写成官网记载的战役。[M8-29 诸葛静](../../archive/M8-29.webp) 也应放在这条线上。

[幻典战灵专题存档](https://web.archive.org/web/20191215205403/http://el.cncgcg.com/background.php?act=details&id=6) 区分日常生活中的幻典灵和参与「幻域冒险」的幻典战灵。普通阅读器上限为六体，比赛奖励另有扩容设定。前者解释了阅读器和幻典灵实体化的关系，不能推导抽包张数。封绘选择赛事意象，未主张某届赛果或参赛名单。

[童话专题存档](https://web.archive.org/web/20160515225620/http://el.cncgcg.com/background.php?act=details&id=8) 将故事定位为黑暗童话，提到擅长格斗的爱丽丝和化身童话角色、为人们带来希望的安桃丝·格林。画中的暗色镜片、追逐与蓝蝶因此有了方向。蓝蝶带路是画面联想。旧参考 [M11-01 银色杀星—小红帽](../../archive/M11-01.webp) 同时具有童话和幻典战灵特征，未将其红斗篷移植给三月兔。

另查 [G1-04](../../archive/G1-04.webp)、[G1-05](../../archive/G1-05.webp) 对照辰轩，[S12-C01](../../archive/S12-C01.webp)、[M1-142](../../archive/M1-142.webp)、[M9-64](../../archive/M9-64.webp) 核对封印与跨系列联动。[S12-A01](../../archive/S12-A01.webp) 和 [S12-B06](../../archive/S12-B06.webp) 可对照 S12 混抽的另两条线。

## 卡名与小字逐张核对

卡号链接指向实际使用的卡图，PDF 链接指向本机同号 V4 单页。检查的是卡名、画面和卡底小字，规则正文仅用于判断表现依据。V4 整理说明标明 S 系列做过 AI 高清化，资料可靠性边界沿用[本地来源说明](../worldview/lore_source_archive.md)。核对文件摘要时，首批 M1、M8 共八张对照 [prints.json](../../data/cards/prints.json)，其余十九张、补核的 S12-C01 及新增十八张对照 [pdf_archive.json](../cards/pdf_archive.json)，完整 SHA-256 均匹配。下表列摘要前十二位，印刷换行合并，标点按中文排版录入。

| 卡号及图 | 印刷卡名 | PDF 卡底小字 | 同号 PDF 与摘要前缀 |
|---|---|---|---|
| [M1-09](../../archive/M1-09.webp) | 赤炎奴兽 | 据说奴兽也有温驯的时候，但无人亲眼见过。 | [489d2c057c8a](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M1/M1-09.pdf) |
| [M1-100](../../archive/M1-100.webp) | 炎狱火海 | 这里的生物不是赤红如火就是漆黑似烬。 | [3c54712bc1b9](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M1/M1-100.pdf) |
| [M1-07](../../archive/M1-07.webp) | 爆锤力士 | 想看最美的火焰流星吗？代价是死亡。 | [4cac9401db6f](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M1/M1-07.pdf) |
| [M1-10](../../archive/M1-10.webp) | 火灵巨像 | 无小字 | [a8f4517ac912](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M1/M1-10.pdf) |
| [M2-13](../../archive/M2-13.webp) | 黄道卫士—卡斯托尔 | 双子宫的晨光夺目而温柔。 | [5968ac37313f](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M2/M2-13.pdf) |
| [M2-66](../../archive/M2-66.webp) | 黄道卫士—波里克斯 | 双子宫的黑夜哀伤而无常。 | [face66f5add4](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M2/M2-66.pdf) |
| [M8-04](../../archive/M8-04.webp) | 天魁 | 星轮危急时刻出现的机体，与具有学习能力的河图合体后，能进化出各种针对性的对敌形态。 | [6f1f4c9bcfaf](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M8/M8-04.pdf) |
| [M8-06](../../archive/M8-06.webp) | 星武拟态·鲲鹏 | 河图从《山海经》一书中学习的空战形态，强大的腾空力可把顽固的敌人挑至高空！ | [f489476d5997](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M8/M8-06.pdf) |
| [M8-68](../../archive/M8-68.webp) | 耀灼闪空白翼光 | 展开光之翼迅疾翔空，切裂敌人的星武技 | [e0882995de56](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M8/M8-68.pdf) |
| [M8-03](../../archive/M8-03.webp) | 出击！轩辕星轮 | “这一次攻击，由我来挡下！” | [8dd733d6f635](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M8/M8-03.pdf) |
| [G1-01](../../archive/G1-01.webp) | 柏骥 | 命若天定谁人怜？竹简随身映界行。 | [e75cc3215b60](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/G1/G1-01.pdf) |
| [G1-03](../../archive/G1-03.webp) | 柏骥（升龙） | 心如明镜，龙游虚空。 | [af88f40f704c](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/G1/G1-03.pdf) |
| [G1-06](../../archive/G1-06.webp) | 墨灵 | 栖身书海枕名篇，烟拂云梢淡墨痕。 | [d15acdd30d7d](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/G1/G1-06.pdf) |
| [G2-15](../../archive/G2-15.webp) | 杀意怒帝—李玄飞 | 被腐败指针所触怒，杀意浓烈到极点的强怒形态，一出手就已是惊天杀着。 | [0a09e6812574](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/G2/G2-15.pdf) |
| [G2-16](../../archive/G2-16.webp) | 沉寂怒帝 | 滚！！！ | [60c419aa9405](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/G2/G2-16.pdf) |
| [G2-10](../../archive/G2-10.webp) | 少年怒帝—李玄飞 | 我会用他的留下的生命和力量打败你！ | [c57190561c53](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/G2/G2-10.pdf) |
| [S12-C01](../../archive/S12-C01.webp) | 魔蚀封印—迪亚波罗 | 被阿斯卡特消灭了身体的迪亚波罗占据了迪亚比露的肉身，吸收了封印的所有力量，成为更高的存在。 | [dd3ab9622f83](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/S12/S12-C01.pdf) |
| [S12-C02](../../archive/S12-C02.webp) | 迪亚比露 | 魔神的灵魂被封印在纯真少女的心里，看似无忧无虑的生活只是圣灵对封印的“保管措施”。 | [a3409eb1e656](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/S12/S12-C02.pdf) |
| [S12-C05](../../archive/S12-C05.webp) | 迪亚比露（封印解除40%） | 少女被恶梦困扰，甚至在睡梦中把房间里的仆人都杀死了。 | [b99053379866](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/S12/S12-C05.pdf) |
| [S12-C09](../../archive/S12-C09.webp) | 破坏魔神—迪亚波罗 | 无小字 | [fd63466f0a29](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/S12/S12-C09.pdf) |
| [M9-31](../../archive/M9-31.webp) | 亚历山大·幻体重甲战神 | 亚历山大皇权帅印集于一体，幻化武威逼人锐势难挡的重甲战神。 | [9235d03bf145](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M9/M9-31.pdf) |
| [M9-27](../../archive/M9-27.webp) | 军霸帝—亚历山大 | 梅花KING，赫赫有名的伟大军事天才，被亲信背叛而亡。从此不再相信他人，自身化为军团，图霸天下！ | [565ea7e789ee](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M9/M9-27.pdf) |
| [M9-83](../../archive/M9-83.webp) | 狄图伊·Fantasy Device! | 幻想阅读器，具有通过超拟真知识阅读感知系统进入体感幻界进行体验，存储幻典灵数据的功能。 | [809f2505c07a](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M9/M9-83.pdf) |
| [M9-24](../../archive/M9-24.webp) | F·R—狄图伊 | 来自美国拉斯维加斯的高手，操纵着扑克牌“背后”的幻典战灵。 | [ec748e5e9d79](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M9/M9-24.pdf) |
| [M6-41](../../archive/M6-41.webp) | 三月兔 | 三月的兔子常常忘乎所以，到处乱跑。 | [b7f08733ba31](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M6/M6-41.pdf) |
| [M6-99](../../archive/M6-99.webp) | 帽匠—安桃丝 | 三月兔只在三月发疯，而帽匠一年四季都是疯的。 | [592834d49769](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M6/M6-99.pdf) |
| [M10-38](../../archive/M10-38.webp) | 禁卫军—爱丽丝 | 爱丽丝跌堕至镜中奇幻世界，一不留神变成了不懂回头的兵士。 | [f7682de18e22](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M10/M10-38.pdf) |
| [M10-36](../../archive/M10-36.webp) | 战车—鲁克 | 十字纵横冲锋陷阵的白色轰速战鬼。 | [07a5b471eadf](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M10/M10-36.pdf) |

### M9 至 M14 的封绘及盒面辨识旁证

M9-17、M9-18 用于确认盒面人物，其余十六张也可从项目竖包详情查看。

| 卡号及图 | 印刷卡名 | PDF 卡底小字 | 同号 PDF 与摘要前缀 |
|---|---|---|---|
| [M9-19](../../archive/M9-19.webp) | 贯索 | 在极刑折磨下所诞生的星武装机，能以发丝编织出各种杀技。 | [fff37d84a14b](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M9/M9-19.pdf) |
| [M9-79](../../archive/M9-79.webp) | 黯丝·天邪鬼蜮杀 | 受到惊吓后，充满敌意的发丝编织成的攻击形态。 | [7387fc95222d](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M9/M9-79.pdf) |
| [M9-81](../../archive/M9-81.webp) | 黯丝·天邪狩魂噬 | 疯狂生长的发丝编织成巨大的恶灵，势将全城吞噬。 | [490cbb8d05e4](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M9/M9-81.pdf) |
| [M9-78](../../archive/M9-78.webp) | 河图·贯索 | I·N制造的钛合金手铐，除了用作拘束道具外，还能收集实验体的战斗数据。 | [256fe19c815c](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M9/M9-78.pdf) |
| [M9-17](../../archive/M9-17.webp) | 莫怜 | 手铐（河图）被星轮所破坏，痛苦的记忆也被M-NOVA洗去，重新找回快乐的少女。 | [15f134e947fb](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M9/M9-17.pdf) |
| [M9-18](../../archive/M9-18.webp) | 实验体 No.3102—莫怜 | “星武装强制觉醒计划”中的实验体，曾受过各种方式的虐待。 | [7437e8117ce7](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M9/M9-18.pdf) |
| [M10-52](../../archive/M10-52.webp) | 地劫 | 神秘莫测的漆黑机体，能在本机与外界的接触面上，创造出一层完全隔离两者的超薄次元断层，任何接触这个断面的质体，都会被吞噬。 | [ea2c3707991e](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M10/M10-52.pdf) |
| [M10-96](../../archive/M10-96.webp) | 天霸红舞阴阳断 | 同时握住『天神枪』与『霸神枪』才能使出的雾刃天魔流里式，尘世间没有任何东西可以挡下这阴阳分断的斩技。 | [03d8741d155e](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M10/M10-96.pdf) |
| [M10-97](../../archive/M10-97.webp) | 风华月隐·幻霞樱杀 | 将弓弦上流出的血液，凝固成红艳的血色花瓣，再散布于空中，遮蔽敌人的视线，制造出多段打击的空隙。 | [181fccd874a3](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M10/M10-97.pdf) |
| [M11-14](../../archive/M11-14.webp) | 前鬼 | 晴明之式神，挟天照之力，得五芒星法印加持，可吸取众妖之力为己所用。 | [04c94d5e08c8](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M11/M11-14.pdf) |
| [M11-15](../../archive/M11-15.webp) | 后鬼 | 晴明之式神，挟月读之力，得五芒星法印加持，有“一莲托生”逆转危难之功。 | [655e47a08b54](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M11/M11-15.pdf) |
| [M11-13](../../archive/M11-13.webp) | 大阴阳师—安倍晴明 | 东瀛大阴阳师之尊，妖狐葛叶之子，拥有通达阴阳的最强法力，支配十二式神。 | [94cb4d347f00](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M11/M11-13.pdf) |
| [M12-18](../../archive/M12-18.webp) | 辉照苍帝—卑弥呼 | 邪马台国的大王，“祭二王女”想象力使其所出现的幻典战灵。与安德列坚研究关于创造信仰和神，使臣民人心所向的治道。 | [69b88af4022a](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M12/M12-18.pdf) |
| [M12-32](../../archive/M12-32.webp) | 现在女神—维尔丹蒂 | 命运神之一，掌管世界“现在”的部分，平衡着过去与未来的关键人物，是三女神中存在感既是最弱又是最强的一位。 | [395c913a1bd4](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M12/M12-32.pdf) |
| [M13-52](../../archive/M13-52.webp) | 暴狱魔神—吕布 | 在这条命运线上，得知自己被王思荼美色所诱，死于任红昌脚下后心有不甘，以阴气为魂，荒尸为身，再次重返乱世，誓斩王任俩姐妹于戟下，以慰怨灵。 | [fde70183d5e0](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M13/M13-52.pdf) |
| [M14-31](../../archive/M14-31.webp) | 铁扇公主 | 又称罗刹女，牛魔王之妻，红孩儿之母，容貌颇为动人，手持法宝芭蕉扇，平素居翠云山芭蕉洞从不出户。 | [500d9724d56b](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M14/M14-31.pdf) |
| [M14-62](../../archive/M14-62.webp) | 阴极芭蕉扇 | 铁扇公主之物，亦为至阴至柔之物，所扇之风带冰寒，烈灼阳刚的天然克星。 | [c965a34aff2b](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M14/M14-62.pdf) |
| [M14-77](../../archive/M14-77.webp) | 火焰山 | 西天之行的必经之路，传说当年大闹天宫，太上老君右边的丹炉被击飞落凡间而形成火焰山，方圆数里灼热无比，火舌喷射如炎魔之爪。 | [418727827fb2](../../../媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/M14/M14-77.pdf) |

### 与旧转录的差异

- M1-100 卡底收在「烬」，旧录作「炭」。M8-04 为「合体」「对敌形态」，M8-06 为「挑至高空」，M8-68 末尾未印句号。
- S12-C02、C05 的项目卡底字段原来为空，复核见「保管措施」「恶梦」。M1-10 与 S12-C09 只见效果文，未补写风味句。
- M9-24 明说拉斯维加斯。M9-27 写到背叛、身亡和化身军团，旧文丢失这段。M9-83 实印卡名带 Device!，旧数据止于 Fantasy。卡底的「幻典灵」按印刷保留。
- M6-41 以单页的「三月的兔子」为准。M10-36 印的是「陷阵」。G2-10 保留印刷的「他的留下的」。这些差异仅涉及核录与展示，不改规则标识。

### 单页版本差异

- [M10-52 的 V3.3 照片](../../../../TheFirst/永轮图鉴v3.3/M10/M10-52.jpg)可复核地劫的剪影、肩刃、光纹和背景街灯。[M10-96 的 V3.3 照片](../../../../TheFirst/永轮图鉴v3.3/M10/M10-96.jpg)与 V4 都写「天神枪」「霸神枪」。前者用反握秘刀和雾幻天霞流，V4 写握住和雾刃天魔流。旧录入中的「天神轮」与这两张图均不合。美术只取斩线和甲形。
- [M10-97 的 V3.3 照片](../../../../TheFirst/永轮图鉴v3.3/M10/M10-97.jpg)与 V4 对血液从何而来的描述有出入，分别涉及驾驶员与弓弦。画面只保留两版共同可见的红色花瓣。M11-13 以 V4 的晴明与式神关系为依据，没有用一个版本的数量推算其他版本的设定。
- M12-18 的 V4 小字按本页所见的「祭二王女」「安德列坚」录入。[V3.3 的 M12-17](../../../../TheFirst/永轮图鉴v3.3/M12/M12-17.jpg)及 [M12-18](../../../../TheFirst/永轮图鉴v3.3/M12/M12-18.jpg)可供比较，避免把相邻编号与不同版本的说明拼成新人物传记。卑弥呼的衣饰与造型采用本项目 M12-18 图。

## 界面和验证

[PackCatalog.gd](../../scenes/PackCatalog.gd) 有 46 个主目录入口：M1 至 M14、G1 至 G2、P1 至 P3、S1 至 S13、9 个经典系列、3 个黄金系列及两款跨系列选览。S5 是仅选览入口，不参与项目抽取。六张 S7 属性封绘是同一 S7 总池的补充分册，见 [S7 预组画册](s7_portfolio.md)。参考图和补充证据另见 [M3 至 M7](pack_art_m3_m7.md)、[早期 S1 至 S7](pack_art_early_s.md)、[P 与 S 后续系列](pack_art_sp.md)、[经典与黄金系列](pack_art_classic.md)。显示分组和项目盒型不自动证明原商品包装形制；S4 至 S6 的实体商品形制仍未确认。

[PackOpener.gd](../../scenes/PackOpener.gd) 每页展示四个目录入口，按组筛选后重算页数。货架支持翻页、滚轮、Page Up/Down 和横向滑动；项目抽取、仅选览与收藏册查询是数字玩法，不能据此还原历史抽率或盒内张数。封绘按需从 [运行图目录](../../assets/illustrations/packs/) 载入，PNG 原画在 [art_sources/packs](art_sources/packs/)。袋装的封边、铝膜、高光和印字由引擎绘制；含 `box` 标记的入口使用项目绘制的盒面框线。减弱动效时关闭入场、扫光、闪光和翻转过渡。

### 包装印字与取景

印字与原画分离，印刷版、货架和撕包页共用同一套排版。画面默认等比居中。题字用正面宽高的相对位置，按原画文件名索引。M2 右上方的小标让开两人的额头，M8、M9、M10 分别露出肩部竖刃、贯索的头冠和地劫的双立角。M5、M7、M12、M13、P1、S5、FH 和 ST 保留顶部的原画，在上方增加与封口同色的渐变区域，少量裁去下端。G1、S12 等包的编号或系列名另行避开撑地的手、茶点、书本等细节。需要查看完整画面时，「欣赏封绘」支持双指缩放、拖动、滚轮和键盘操作。

[包装图录清单](../../deliverables/包装图录/index.json) 有 **52 张封绘图和 8 张陈列盒图，共 60 项**：52 张含 46 个主目录封绘和 6 张 S7 属性图；8 张盒图为 M9、M10、M11、M12、FIRST（一周年）、ANN（二周年）、GODDESS（新生女神篇）和 SD（八部众三盒拼画）。52 张竖幅封绘为 1200 × 2000；8 张陈列盒导出图为 2200 × 1640。这些像素值是数字图档尺寸，不是实物尺寸。成品核对记录见 [M3](../../deliverables/包装图录/packs-m3.png)、[M10](../../deliverables/包装图录/packs-m10.png)、[S7](../../deliverables/包装图录/packs-s7.png)、[龙域乱斗](../../deliverables/包装图录/packs-s7_fire.png) 和 [M11 陈列盒](../../deliverables/包装图录/boxes-m11.png)。包装印记、封口和侧印均为项目设计。

独立导出可遍历 `PackOpener.PACK_CATALOG`，用 `PackOpener.create_package(info.id, artwork)` 创建 3∶5 静态袋/盒包装控件，推荐 1200 × 2000；传入纹理时直接采用，不会再加载一次。M9 至 M12 等陈列盒另由 [BoxDisplay.gd](../../scenes/BoxDisplay.gd) 绘制：鼠标或触控拖动检查盒面、盒顶和书脊，可切换完整盒绘、盒顶原画，并在周年款及 GODDESS/SD 间跳转。盒面、盒顶和书脊由同一组空间向量正交投影到画布。模型尺寸为程序参数，实物比例仍待核。SD 把三只卡盒的连续背画投影成三盒拼画。M9 至 M12 的「看陈列盒」仍通过 `PackOpener.open` 的 `on_box` 回调传递父控件和编号。

[PrintShowcase.gd](../../scenes/PrintShowcase.gd) 在货架与参考区先用缩略图，打开单卡时读同号大图。参考卡列表只用于展示。[封绘身份表](../../data/cards/illustration_cast.json) 按图与实印号分列人物、所在位置、器物和借用的意象。参考卡上的「画面解读」标出出处与推断。GT 的第四张 GT-90 补证左后方的工程机兵，S12 的第四张 S12-C01 补证封印。仅用于说明动机或阵营的人物不作为出镜角色。系列包从 `CardDatabase.get_all_cards()` 中同前缀卡随机抽取，跨系列包继续使用 [ScanArt.related](../../scenes/ScanArt.gd) 的关键词结果。五张和八张均为数字模拟规格，参考卡和末位均无保底。S1、S2、S3、S6 各有 6 张候选，S10 有 7 张，以上每次抽 5 张。S5 仅 4 张，允许看图和查阅，关闭抽取入口。编号有登记而无图的牌保留卡号、卡名并注明「原图待补」。

[PackContents.gd](../../scenes/PackContents.gd) 提供按卡号与卡名检索的收录页，每页最多请求 12 张缩略图。除抽取范围外，同号的 `get_catalog_cards()` 数据和 33 张有扫描图的独立实号也可查阅，另标「仅看」。例如 GT 收录 175 张，其中 86 张参与项目抽取。QX-108、GT-143、GT-88、GT-87、GT-90 是封绘依据，均在展示范围。ST2 计入正式编号 62 张，其中 58 张参与抽取。旧库的 ST1-60、61、62 和实印 ST2-60、61、62 指向同三张卡，附页保留旧号来源，不能把旧号再次算入种类或并到 ST。

详情按钮「项目收录」显示当前可检索的卡牌记录数。M9 至 M12 盒页展示的发售日、卡种数与每包 8 张，按各自官网商品页读取；例如 M10 盒页标 2014-09-30、100＋4 种，项目本地收录有 100 条，官网列 104 种。FIRST 与 ANN 依周年公告，GODDESS 与 SD 依第九版图透和三副起始卡组公告；日期精度和公开内容见[包装资料](../cards/official_pack_sources.md)及[历史索引](../cards/pack_history.md)。它们证明商品节点、已公开数量或构成，不证明项目新绘盒面的历史真实性。历史规格、当前收录和项目模拟抽取分别统计。

### 八张项目陈列盒图的来源边界

[BoxDisplay.gd](../../scenes/BoxDisplay.gd) 将四款 M9–M12 商品盒、一周年和二周年纪念款、新生女神篇套装、以及八部众三只塑料卡盒拼画放入可拖动浏览的同一界面。**八张盒面、盒顶与三盒拼画都是项目新绘。**官方资料用于核对商品名、预告日期/月份、装量及已能辨认的角色或商品构成，不证明这些新图还原了旧盒的版式、印刷文件或材质。来源目录可在[官方资料索引](../worldview/official_source_index.json)逐项复查。

| 项目图 | 可证资料 | 新绘范围与待核边界 |
|---|---|---|
| M9–M12 | [官方商品资料](../cards/official_pack_sources.md)分别列出商品名、日期、卡种数与每包 8 张；商品照片供辨认盒/袋上的旧人物和构图。M9、M10 均见商品番号 1054，原资料已注明，不能单独据此判为错号。 | 面、顶面和侧面按同号卡重新构图。盒面中人物的逐一对应是图卡比对结果，不是官网给出的角色名单；目录标注 M9 104 种、M10 104 种、M11/M12 各 84 种，不等于本地已收录卡数或本项目抽包池大小。 |
| FIRST（一周年纪念包） | [2009-12-22 公告](https://web.archive.org/web/20101018034549id_/http://www.eltcg.cn/showtopic-1064.aspx)预告 12 月 28 日上市并介绍八仙、四象。 | 盒形、合景、盒顶四象与面上人物编排为项目设计；公告不能证明原盒正反面或盒内卡表。盒面参考卡有后期编号，已在 `BoxDisplay.gd` 注明不能当作当年装包清单。 |
| ANN（二周年纪念包） | [2011-01-11 公告](https://web.archive.org/web/20120630031940id_/http://www.cncgcg.com/el/article/524288)预告 1 月 15 日发售，列 MR、GT、M1 各三包及沉寂怒帝、时空方舟·无限冒险号两张烫金 SP。 | 公告图暂不可读；盒面依据同名再录卡新画，盒顶舰长取卡图参考。不能据此认定旧盒的正面画稿、开盒结构或新增人物出现在历史盒顶。 |
| GODDESS（新生女神篇） | [旧站产品表](https://web.archive.org/web/20120630031954id_/http://www.cncgcg.com/el/Product.jsp)列 2010 年 10 月与 S4；[2010-09-04 论坛帖](https://web.archive.org/web/20110128033625id_/http://www.eltcg.cn/showtopic-3058.aspx)列三副起始卡组；来源表核实名称为 S4、S5、S6。 | 盒面把三组神话主题放在一起是项目新绘。公开资料未给出每一组独立盒形或封面，也未核明确切发售日；`2010.10` 是界面采用的月份标注，不据此声称精确上市日。 |
| SD（八部众三盒拼画） | [2010-09-16 第九版图透公告](https://web.archive.org/web/20110127072247id_/http://www.cncgcg.com:80/el/article/327680)说明套装随附三个八部众图案塑料卡盒。 | 三段连续背画、人物位置、透明盒边和三盒可拖动投影均为项目设计；公告证明赠品数量与题材，未提供可验证的原始三盒图样或拼接方式。界面日期只记公告月份 `2010.09`，不把发布时间当作已证发售日。 |

### 有包装的补充图档

这 33 个展示键来自对两张登记表和归档图逐号比较。每个标题由实际卡面核对。M13、M14 法力石和 MR 指示物的标签含检索描述。S13-B01 的照片反光、MR-57 仅有小图，保留待核标记。M5-100 的首字可辨言字旁，保留卡面「谴责」。[M1-34SP 另照](../../archive/M1-34SP-photo.webp) 和 [P3 未定号附件](../../archive/P3-UNK.webp) 不作为新的独立编号。下表只用于检索，未补写效果或卡底小字。

| 分组 | 可核对的原图 |
|---|---|
| M2 | [M2-106 生灵涂炭](../../archive/M2-106.webp) |
| M5 | [M5-100 谴责](../../archive/M5-100.webp) |
| M13 | [M13-79 火属性法力石（无字）](../../archive/M13-79.webp)、[M13-80 水属性法力石（无字）](../../archive/M13-80.webp)、[M13-81 风属性法力石（无字）](../../archive/M13-81.webp)、[M13-82 地属性法力石（无字）](../../archive/M13-82.webp)、[M13-83 光属性法力石（无字）](../../archive/M13-83.webp)、[M13-84 暗属性法力石（无字）](../../archive/M13-84.webp) |
| M14 | [M14-79 火属性法力石（无字）](../../archive/M14-79.webp)、[M14-80 水属性法力石（无字）](../../archive/M14-80.webp)、[M14-81 风属性法力石（无字）](../../archive/M14-81.webp)、[M14-82 地属性法力石（无字）](../../archive/M14-82.webp)、[M14-83 光属性法力石（无字）](../../archive/M14-83.webp)、[M14-84 暗属性法力石（无字）](../../archive/M14-84.webp) |
| S6 | [S6-07 迪亚比露（封印解除99%）](../../archive/S6-07.webp) |
| S9 | [S9-108 宁静](../../archive/S9-108.webp) |
| S12 | [S12-B20 石化术](../../archive/S12-B20.webp) |
| S13 | [S13-A15 火舞炎阳](../../archive/S13-A15.webp)、[S13-A17 烧毁](../../archive/S13-A17.webp)、[S13-A18 火球术](../../archive/S13-A18.webp)、[S13-B01 卡名待核](../../archive/S13-B01.webp)、[S13-B02 冰钻虎](../../archive/S13-B02.webp) |
| WD | [WD-34 剑刃螳螂](../../archive/WD-34.webp)、[WD-91 魂之锁](../../archive/WD-91.webp)、[WD-110 奇迹战士—安达米昂](../../archive/WD-110.webp) |
| DF | [DF-01 天地魔王龙](../../archive/DF-01.webp) |
| MR | [MR-57 英灵指示物（小图待核）](../../archive/MR-57.webp)、[MR-58 骷髅兵（指示物）](../../archive/MR-58.webp) |
| GT | [GT-177 雷电化身—菲特尔](../../archive/GT-177.webp) |
| ST2 | [ST2-08 青鳞歌姬](../../archive/ST2-08.webp)、[ST2-60 海岚狂风](../../archive/ST2-60.webp)、[ST2-61 圣石巨龙](../../archive/ST2-61.webp)、[ST2-62 亡灵军团](../../archive/ST2-62.webp) |

### 只在收藏册查阅的补充图档

[全库收藏册](album_browser.md) 还收录下列 15 个检索键。这四个前缀没有独立货架入口。与上面的 33 个键合计，`ARCHIVE_TITLES` 登记 48 个检索标题。EL-15 只有小图，卡名可与 [M5-102](../../archive/M5-102.webp) 比对。SP-37 拍照反光，卡底小字待核。SP-44 卡底仅见「SP」，数字 44 沿用图档号检索，实印编号待核。

| 分组 | 可核对的原图 |
|---|---|
| EL | [EL-15 月宫—广寒](../../archive/EL-15.webp) |
| PA | [PA-05 赤壁之战](../../archive/PA-05.webp) |
| SP | [SP-12 百鸟归巢](../../archive/SP-12.webp)、[SP-15 燧族超激战](../../archive/SP-15.webp)、[SP-28 星辰分断烈斩魄](../../archive/SP-28.webp)、[SP-35 未来的梦境](../../archive/SP-35.webp)、[SP-36 灵魂奉献](../../archive/SP-36.webp)、[SP-37 火神](../../archive/SP-37.webp)、[SP-44 愤怒日历（编号待核）](../../archive/SP-44.webp)、[SP-108 星之独眼剑士—逃](../../archive/SP-108.webp)、[SP-142 地对空爆破战术](../../archive/SP-142.webp) |
| SS（四张均已加入对战） | [SS-03 亢宿](../../archive/SS-03.webp)、[SS-06 心宿](../../archive/SS-06.webp)、[SS-13 星宿](../../archive/SS-13.webp)、[SS-22 毕宿](../../archive/SS-22.webp) |

### 回归检查

[test_pack_art.gd](../../tests/test_pack_art.gd) 核对各项题字是否超出封面、等比取景和六张分册的展示边界。用内存收藏逐项核验 46 个包装、127 张封绘参考卡的展示与抽取范围、缩略图与大图、方向键、Esc、焦点恢复、滑动取消、缩放拖动、缺图、快速重入、只读收录、附页及五张与八张模拟。另在独立用户目录用 Godot 4.7 和 Xvfb 核对货架、单包、收录页、开包与翻牌结果，以及独立 1200 × 2000 包装。由首页实际点击进入开包后，依次验证了收藏册、陈列盒、原卡及原画的返回焦点与只读行为。1024 × 576 下另以 144 设计单位的按钮高度检查移动端布局，该项为模拟窗口。

## 生成记录

内置 ImageGen，`transparent_background=false`。每幅独立生成 1024 × 1536 PNG，以表中顺序传入 `archive/<卡号>.webp`。初轮未传入对应实卡的八幅草稿均弃用。下列为入选版本的实际输入，先取公共段，接一个半角空格再接对应图的专用段。局部修正每次只传入上一步的完整成图，单独使用该次修正提示词。原卡与 PDF 均保持原样。

### 公共段

```text
Adapt the user-supplied card illustrations into ONE fresh original narrative illustration in the same graphic language as the source paintings. These images are art and story references, not a layout. Draw a NEW moment in time and a striking NEW camera angle. Keep silhouettes, palette, distinctive materials, brushwork, intentional areas of quiet negative space, and the era-specific personality of the original Chinese illustrated cards. The finished image is only the artwork, in a FULL-BLEED portrait 2:3 composition. The most important face or object should be large, clear at thumbnail size, and centered in the middle 60% of the canvas, leaving the top and bottom 15% of the painting calmer for a later title. Continue the painting to the edges. Omit all card graphics, frames, UI, titles, lettering, numbers, stats, symbols from card corners, watermarks, packaging, captions, labels or signatures. No technical diagram, no generic fantasy filigree, no 3D render or glossy modern game icon.
```

### m1.png

```text
M1, volcanic fury. The first reference defines the ONLY beast in this painting: the fierce elemental sabertooth of obsidian skin split by brilliant lava, feral feline anatomy, prominent two long lower tusks, open molten jaws, red flares streaming from its spine and pointed ears. The second reference sets the geographical mood of the violently erupting dark volcano with ash clouds, lava veins and one flaming meteor. References 3 and 4 are for the high-contrast red-hot and coal-black palette and rough painterly material treatment only. Show the creature leaping sideways across a fresh fissure, changing direction with its immense claw tearing into a rock shelf in the foreground and fangs bared to the right; shoulder and angry face huge in the center. Direct the fiery sparks and brush marks in one diagonal leading from the lower left paw toward the erupting mountain behind. Powerful scarlet, intense orange light and inky purple-black rocks, patches of powder blue ash sky. Use elemental obsidian and fire, no man-made ornament, no metal armor, no people or buildings.
```

### m2.png

```text
M2, morning and night in the house of Gemini. A new interlaced allegorical double portrait with the two adult celestial warrior women from the supplied art. Respect the originals' delicate painted faces, distinct paired jewel mirrors, high key light and flowing fabrics. The radiant adult woman from reference 1 has light golden hair and a flowing white classical gown with slender golden bands on her arm, in a greenish lemon-gold first light. The solemn adult woman from reference 2 has long silver-blue hair, flowing indigo classical gown and silver armband, surrounded by lunar blue night. Two elegant faces in opposite three-quarter profiles close together, back to back, waist-up, head and shoulder portrait, fully clothed, teal blue-eyed knight gazing soberly out to the right in the foreground, golden-haired guardian looking gently to the left from behind. Their long hair and flowing garments sweep down in opposing arcs. Two small levitating ornate hand mirrors amid the fabric, gold on the light side, dark blue on the night side. One large luminous white circle behind them unifies night and dawn. Mist and distant stone columns, pure colored open air, subtle light. Preserve softly modeled ethereal early digital fantasy painting. No god keys, no crowns, no swords, no cartoon outlines, no split panel or central divider.
```

### m8.png

```text
M8. Reference 1 supplies the precise design of the scarlet and burnished gold humanoid combat machine, its swept-back horned helmet, rounded layered silver shoulder plates and slender spear. Reference 2 supplies the dark indigo and red twin-fin flight hardware and high-altitude azure atmosphere. Reference 3 supplies the fan of flat white-blue LIGHT wings. Depict the dramatic instant the mech banks into the path of an attack to shield someone off-frame. Low three-quarter angle, red masked face and near shoulder large in the center, foreshortened red plated forearm deflecting one streak of light, one spear gripped in the other hand trailing obliquely behind, bright wings of white-blue projected light igniting behind its two indigo stabilizer fins. Head, torso, flight gear and outstretched arm dominate, lower body recedes. Clearly show one humanoid mech, not an animal, not multiple vehicles. Far below it are sunlit cloud banks and the curve of a vivid blue ocean. Early 2010s hand-painted illustrative mecha realism of image 1 with metal brush highlights, crisp dark contour accents and bright open sky. No human or pilot visible.
```

第 1 次局部修正

```text
Use case: precise-object-edit. This 2:3 portrait is the edit target. Make a minimal anatomy correction to the flying robot's outstretched mechanical palm and foreshortened far leg ONLY. Preserve the dynamic pose, helmet, lighting, armor, graphic brushwork, wing spread, spear, composition, background, colors, proportions, and edges of this original image. Keep the robot's outstretched palm at the same place. Refine the count of digits, show exactly four upright articulated fingers plus the existing thumb. The missing little finger should be a small, clearly separate, slightly bent armoured digit to the far right of the other three on the sky, above the impact beam. Each of the four fingers has distinct silver phalanges and red edges, each attaches to one knuckle. The beam still hits the center of the palm. Beneath the robot's waist and behind the existing front leg, reveal the far bent leg in perspective on the viewer's LEFT, knee and foot pointing back and away to the left as if foreshortened, clearly belonging to the same robot. Keep the existing front leg entirely unchanged. No lettering or graphics, no additional characters or parts.
```

第 2 次局部修正

```text
Local fix only: add ONE extra robot finger between the 2nd and 3rd upright mechanical fingers of this picture. The open palm currently has three upright fingers and a thumb, a total of four digits. I want one more finger. Redraw all of the silver fingers slightly narrower to fit all FOUR of the upright silver digits within the same space. Show four red metallic silver-tipped robot fingers fanned out from the top of the palm, each separated by a dark gap from its neighbor, plus the existing horizontal thumb below these fingers in its current place. FIVE mechanical digits in total. Keep the left edge of the fingers, the light beam and everything else unchanged. Do not change the armor, pose, helmet, blue ocean, color, style, outstretched hand, spear, legs, or portrait composition. No text.
```

### g1.png

```text
G1, the traveler and his ascension. Image 1 defines the young, nimble martial artist's exact appearance, bright blue and yellow-trimmed traditional clothes, maroon scarf, dark short sleeves, loose blond forelocks with the rest tied in a low ponytail and a cylinder of green bamboo manuscript slats strapped across the back. Preserve his facial proportions and mischievous brash grin. Depict him in profile seen looking back over his shoulder, balancing high on a windblown summit. His head fills the right center, upper body large, scarf trailing toward the left. A sweep of expressive black ink from his manuscript case curves around his silhouette and within that same brushstroke the russet-scaled dragon face of image 2, with its backward ivory horns, cyan eyes and amber flame mane, emerges from the ink over his left shoulder. The dragon is a portent of his transformation, not a separate mount. Image 3 is for the expressive black ink atmosphere only, do not draw the old man. Clean dark hand-inked cel outlines and simple, bold color blocks on a luminous sun-yellow paper ground softly shifting to peach, spacious like image 1. No writing, no architecture, no ornate jewelry.
```

第 1 次局部修正

```text
Use case: precise-object-edit. The supplied 2:3 portrait is the edit target. Preserve ALL of the existing painting exactly including brushwork, composition, palette, eyes, expression, background, pose, aspect ratio and edges. No text or added effects. Only correct the digit anatomy of the prominent hand. At bottom left, the hero's outspread bare hand resting on the rock currently has one thumb and only three long fingers. Add the missing little finger to the far left edge of this hand. Show one thumb on the right and FOUR clearly separated, natural, tapered fingers of differing lengths fanning across the rock to the left, five digits total with visible tips. Mind the perspective and natural palm. Do not modify the hero, scarf or dragon.
```

### g2.png

```text
G2. The furious emperor. Images 1 and 2 are the costume and style references for the same armored ruler, image 3 only for his younger self's burning eyes and fierce tenacity. Depict one figure, in the armored form, caught at the instant stillness becomes anger: his black-iron gauntlet opens near the viewer and a single blazing yellow-orange flame comes to life above it, throwing sharp red light onto his narrowed eyes. Tight three-quarter portrait of his upper body, turned toward the viewer, long rough windblown burgundy-black hair swept to the right, lower face half hidden by high black collar. Broad layered midnight cobalt pauldrons with a red angular inlay and triangular ivory-gold clasp with a small glowing round core at his waist. Cape rippling like an ink-dark sea behind him, slashing yellow flame against a largely quiet, electric indigo void. Intense, stylized, high contrast hand-painted manga art, powerful graphic black brush shadows of reference 1, rough opaque highlights. No crown, no alternate face, no text, no companions.
```

第 1 次局部修正

```text
Use case: precise-object-edit. The supplied 2:3 portrait is the edit target. Preserve ALL of the existing painting exactly including brushwork, composition, palette, eyes, expression, background, pose, aspect ratio and edges. No text or added effects. Only correct the digit anatomy of the prominent hand. At lower center, the palm-up armored gauntlet with fire in its palm needs a distinct small, curled black armored pinkie visible on its far right edge, next to the existing group of three armored fingers. The thumb at the left of the flame stays. Clearly show five digits in total: one thumb on the left and four fingers in a curved row facing us with the pinkie shortest on the right. Make the additions consistent with the angular geometry and orange highlights of the existing gauntlet, do not change the flame.
```

### s12.png

```text
S12. The uneasy secret of the ordinary day. Reference 1 is the daytime scene: the same small orange-haired girl wearing a high-necked, fully covering Victorian blue day dress with white ruffled sailor collar, a bright blue hair bow and blue flowers, a haircut with blunt straight bangs and delicate, round, dark brown eyes. Respect the reference's wholesome, age-appropriate storybook proportions. Reference 2 provides the swirling dream palette and subtle eye-shaped shadows hidden within her long orange hair. A new composition: a waist-up portrait of the girl in three-quarter view at afternoon tea, recoiling ever so slightly with surprise as she notices that the tiny lavender fluted pudding on a silver saucer casts a very long shadow rising into eerie, half-hidden violet eyes on the wall. She looks at the strange shadow to the left, not at the viewer. Her golden hair streams in a single wave toward the violet side of the scene. Show the transition from the warm cream sunlit sitting room with yellow flowers to a violet dream in a single image, no dividing line. One tranquil, bittersweet, magical illustration, no harm shown, no contact with the shadow, no extra figures, no mirrors, no chains or symbols, no gothic castle. Stay close to the delicate anime linework, distinct saturated color blocks, softly feathered cel shadows, and gentle expression of the supplied cards.
```

### phantom.png

```text
Theme of the phantom legion. Reference 1 is the spectral heavy cavalry, ruler 2 establishes the golden lance and russet cape color, 3 the exact disintegrating white, red circuit and spade fantasy reader, 4 the airy handling of flying playing cards. A new scene. One spectral heavy cavalry figure on a black warhorse bursts diagonally toward us out of a dissolving, tilted, white electronic playing-card reader. Its own armored body is materializing through red copper circuit tracery into steel. The horse's large silver ornate battle mask with a central upturned horn and orange eye is the foreground focus, the helmeted rider behind in silver closed armor, fine gold edging and a single tall thin curved gold crest. A long polished gold lance is tucked forward. Flowing rust-red cape. Small black club suit shapes and white card fragments scatter about against turquoise lightning, clean ivory white open air and an amethyst honeycomb glow. Use the painted metal crosshatching, contour control and weight of the source, not a plastic render. No book, no visible human face, no numbers or words, absolutely no card frame at the borders of the painting.
```

### fable.png

```text
Fairytale theme. The white March Hare from image 1 in his deep plum magician's top hat with brown buckle strap, long pink-lined ears, one small gold monocle, bright blue bow tie and purple tailcoat is dashing headlong from right to left around a checkerboard path that turns into a dizzying spiral in the air. He has a sharp, intent golden eye and his cape and ears fly backward. Keep the determined face, paw gestures and unusual enchanted gold-rimmed purple lightning stopwatch from image 1, flashing yellow electricity as it swings from his outstretched front paw. Image 2 inspires a few luminous cyan magic butterflies escaping in his wake. Images 3 and 4 are ONLY background references for the chess pattern, levitating white knight and white rook and tiny floating mirror fragments. No other character. Dramatic low viewpoint, dynamic bounding action with a large central face. Luminous electric golden streaks against a mostly quiet ground of deep plum and teal. A whimsical early 2010s painted cartoon illustration with the rounded soft fur and warm highlights of the first image. No words, no numbers visible on any watch or background.
```

### m9.png

```text
M9. The central subject is GUANSUO, a futuristic Star-Armed Machine with flowing, luminous orange-gold HAIR. Show this single mechanical being airborne above a nighttime city, sweeping golden threads from its head into a sharp circling spindle of light. The first reference determines the EXACT design of this distinct elegant robot. Its tapered armored torso is burnished deep aubergine and raisin-black metal with rose-magenta enamel sheen, smooth stylized segmented limbs. Its inset narrow white eyes gleam in a completely featureless dark mask without mouth. Match the tall pointed central helmet blade, angular pink side fins like swept upward ears, symmetrical violet cheek plates, and round orange inset at the waist. Its extraordinary orange-gold mane erupts behind its head, sweeping across the picture in the breeze and winding in a bright graceful loose spiral about one raised, fully articulated hand to form the sharp glowing hair drill technique in reference 2. Brilliantly clear silhouette, commanding foreshortened low camera angle with the hand to one side, face visible and large near center. Frame from mid-thigh up, no human pilot, no letters. Reference 3 supplies a low row of glass skyscrapers lit in luminous pink against a plum, ink and violet-black night. Reference 4 gives a visual memory: a single disconnected pair of dark barrel-shaped titanium cuffs with a faint amber circuit pattern tumbling small in the very lower left foreground. Maintain dark indigo and amethyst sky visible, separate arcs of golden hair tapering into fine individual brushstrokes. Taut clean graphic 2010s Chinese illustration, quiet shadows with very precise, warm glints on metal. Avoid clutter. No animal, human, nudity, cavalry, medieval armor or wings.
```

第 1 次局部修正只传入上一幅图。

```text
Use case: precise-object-edit. This full vertical 2:3 portrait is the edit target. Keep the entire existing painting unchanged, including the gold hair spiral, violet robot design, face plate, head fins, night sky, city, cuffs and colors. Correct only the hands. The raised hand on the left of the picture shows four long fingers without a thumb. Preserve those four separate digits. Add a clearly visible angled opposable purple thumb coming from the lower left of that palm, so there are five articulated digits in all, lit by the same fine amber edge light. The smaller distant hand on the right of the picture already has a thumb on the left, and needs a fourth long finger at its right edge, making five digits. Preserve the sharp, tapered style of both metal hands, lighting and perspective. No new graphics, no letters, no border.
```

第 2 次局部修正只传入上一幅图。

```text
Use case: precise-object-edit. This 2:3 portrait is the edit target. Keep this artwork intact, particularly the near large hand at the upper left. Correct ONLY the small far hand at the extreme RIGHT BORDER of the image. Look at the hand next to the right edge of the picture, halfway down. Its small dark metal fingers are silhouetted on a plum purple area of sky. Add a distinct fourth long metal finger with its own fingertip between the thumb and the existing three segmented fingers. Show a distinct five-digit silhouette with one thumb and four fingers. They are gently curled, lit by amber edges of light. Preserve the existing line work, colors, pose, composition and style. No new graphics or other changes.
```

### m10.png

```text
M10. Use the FIRST source as definitive for the silhouette, mechanical design, colors and paint handling. Depict ONLY the elusive black Star-Armed Machine Dijie in the instant before slicing through the airborne shards of its dimensional rift, moonlit night above a city. Low three-quarter aerial camera banks with it. Foreground imposing upper body at a sharp diagonal, huge squared layered black shoulder plates with vivid crimson tracery, an angular black helmet with TWO tall straight close-set silver-edged vertical horns like long fins; a small white-hot red optic crossing the eye slit in a thin horizontal glint. Preserve the twin shorter upright black blade-fins at the far shoulder. A single slim lime-yellow luminous blade, straight and sharply tapered, cuts across the waist rising toward the right. A long red blade-like streak passes behind its head. Ref 2 clarifies the silhouette of the head and the hard crossing scarlet attack strokes on the distant sky, ref 3 adds a FEW fleeing crimson petals through the shadows. No human pilot or other figures. Compose with a cool cobalt to pale powder blue clear upper sky for the top fifth, one huge blue-white moon cropped in the upper left, long diagonal rows of cyan and white city lights far below the black armor, a few floating pale shards near the wrist vanishing against the edge of a fine translucent tear in space. Keep plenty of actual ink blacks and subdued cobalt negative space, fine white enamel highlights, brutal geometric facets; high contrast, minimal graphic red light against very dark cool blacks. Recreate the gritty painterly grain and energetic brush marks of the source illustration, no ornamental metalwork, no extra shoulder guns, no wings, no lettering.
```

第 1 次局部修正只传入上一幅图。

```text
Use case: precise-object-edit. This 2:3 portrait is the edit target. Preserve ALL of the existing painting including its powerful camera angle, jet-black helmet, tall paired straight horns, red eye glint, armor, crimson slash, lime green luminous blade, rough brushwork, city lights, blue sky, shards and dark shadows. Change ONLY the near black mechanical hand at the lower left. Make a tightly closed black armored fist gripping a short dark hilt solidly, believably connected to the existing neon yellow-green blade crossing the robot's waist. Show four articulated black armored fingers of matching lengths curled around the grip, short thumb lying across the fingers, reflective angular edges and restrained red reflections. Keep the blade on the precise same diagonal and position. No other changes, no new weapons, do not add any type or lettering.
```

### m11.png

```text
M11. Paint the exact two four-armed celestial shikigami of the references as an intricately inked, highly legible double portrait in open blue space scattered with sparse white stars. Sun and moon, the summoner Seimei's paired protectors. New sweeping defensive choreography: upper left and a half-step farther back is the red-and-gold spirit of the SUN (reference 1), head turned outward to our left, a double-edged gold axe bearing a tiny oni mask in one red fist, a golden sun disk behind its horned helmet. Lower right, slightly closer to the viewer is the other spirit (reference 2) in deep sapphire, silver and cold white, turned outward to our right, holding a single ringed curved trident staff at the outer right edge, lifting one palm to ward off danger. A crescent moon glows behind the blue spirit's head. The figures share a strong diagonal, almost back to back, exactly one helmet, one torso, one luminous round breast jewel and four correctly connected armored arms each, some secondary arms fall behind the silhouettes. Crop dynamically at the hips. Match both ornate mask silhouettes and horn shapes exactly, retain the floating, curved horizontal blades fanning out behind them; keep their axes and staffs distinct. A single fine white five-point line sigil crosses the distant indigo sky through the bright gold horizon just below them. Strong clean contour drawing, sharp high-contrast painterly cel highlights, primary colors, dotted star fields and painted highlights as in these very specific early Chinese collectible card illustrations. Two large readable heads and torsos dominate the central band. No additional characters, no portals, no clouds of debris, no ornament beyond those in the references.
```

第 1 次局部修正只传入上一幅图。

```text
Use case: precise-object-edit. The supplied 2:3 portrait is the edit target. Keep the full drawing and composition intact, including the two masked metal beings, helmets, poses, weapons, halos, starry sky, line art and color rendering. Each guardian is a four-armed being. Make only these small anatomical corrections. 1. The outstretched red palm in the UPPER RIGHT must have one thumb plus FOUR separate segmented red fingers of natural differing lengths. Add the missing little finger on the far right edge so that all five armored digits are clearly seen. 2. The blue palm facing us in the center left must show a thumb on the right plus FOUR natural-length segmented fingers. Add a short little finger on the far left, five armored digits total. 3. The red guardian has only three visible arms. Add its fourth matching red armored arm coming out on the LEFT behind the arm with the golden axe, forming a clenched red fist clearly silhouetted on the left at the level of the red guardian's golden belt. The guardian's pair of outstretched arms on the right remain as they were. Leave all other aspects of the existing drawing unchanged.
```

### m12.png

```text
M12, the two paths of fate. One single figure: the queen and shrine maiden Himiko from the FIRST illustration. Use the EXACT proportions, round black eyes and short dark green bob with two long side locks held with golden tubes, the little central round gold forehead disk, huge turquoise comma-shaped magatama pendant on a scarlet cord, cobalt layered shoulder pieces, long white sleeves, braided white rope over a red sash and sweeping cream scarf. Fully clothed, solemn and compassionate. Keep her endearing folktale proportions, giant solemn eyes and strong black contours. In a fresh floating three-quarter pose, looking right, she cups one hand with natural fingers to contemplate two trail-like paths of small colored flecks branching from the same seed in her palm. The other hand hidden inside a trailing sleeve. A distant halo of seven golden triangular sun rays arches behind her dark hair. The blue-and-white wave arabesques of the original curl into two diverging streams around her, echoing the way one choice might split a fate. Reference 2 is solely for a pattern: on one path work in a single thin curving bronze strand and a few stylized golden flowers from the present goddess's illustration. Do not depict the second woman or a second Himiko. Strong, calm negative spaces on deep indigo, clear golden ochre and vermilion. Follow the FIRST image's distinctive hand-painted paper texture and soft matte gouache, decorative flat shape design and crisp contours, no high gloss or realistic rendering. Keep the face very legible and large at center, no inscriptions, large ornamental borders or title.
```

### m13.png

```text
M13, a revenant in a different thread of fate. A powerful close portrait of the undead general Lü Bu from the single reference on a lightning-struck battlefield. His heart still beats with resentment. Frame the panoramic blue night and red wind around a tight low camera looking up at the enormous warrior twisting toward us through his own torn banner. A heavy long Chinese halberd shaft cuts diagonally from the lower left foreground past his helmet, its silver spearhead and crescent side blade catching lightning above his far shoulder. One armored gauntlet clenches the shaft near his breast. The face and upper body dominate the center. Follow the reference's precise bronze-black demon helmet with raised ivory horns and central teardrop cutout, flared white hair, dark narrow cheek guards, red-lit eyes, angular bearded human face and scowl. Blackened silver segmented Chinese armor inlaid with smooth brass spirals, crescent spikes on the high shoulders, the small circle at his breast, vivid tattered red cloth blown across the cobalt-blue storm. One glimpse of his mount's jagged ivory face armor and dark mane at the lower right edge. White lightning divides the sky behind him into forked paths; a line of distant, ghostly tattered spear banners in blue haze, no visible secondary fighters. Preserve the reference artist's vigorous layered brushwork, strong angular contour shapes and concentrated warm rim light on ochre metal. Striking blues, richly saturated blood-red cloth, cool black, pale brass. Omit modern machinery, crowns, extra weapons, skull faces, gore, writings or glyphs.
```

### m14.png

```text
M14. Princess Iron Fan, an adult woman from Journey to the West, begins to fan a cold wind through a round lattice window. Portrait of serene self-possession in the face of a mountain of fire. Reference 1 is the definitive portrait and surface technique. Her face is in three-quarter view with steady dark red eyes, straight blunt violet bangs, chin-length violet sidelocks and high bun beneath golden hairpins with a ruby stud on each and two cascades of delicate gold and pearl tassels. Her deep red silk robe with billowing sleeves, delicate black floral lace and curled darker red cloud patterns is drawn closed high at the neck and modestly across the chest. Upper-body character closeup, sleeves billowing round her. The central prop is very important: she holds by a slim dark red handle the exact fan in the second reference. It is a rigid green banana LEAF shape with paired diagonal dark veins and a gold central rib, encircled by big openwork gilded cloud scrolls, two tiny round green inset studs and one faceted red pointed tip. Keep the whole ornate leaf clearly readable, poised diagonally beside her cheek, confined to the center-left of the painting, not covering her face. With a flick of her wrist the first icy green ribbons of wind run out across the bottom from that fan. The third reference supplies distant, jagged, blazing peaks through the right half of a serene Chinese circular window, molten orange flames curling like claws and a hazy fire-red sky. Rich jade against scarlet, especially the crisp emerald leaf; let deep burgundy shadows and dark foliage settle at the edges. Repeat the textured, mosaic-like brushwork in the window of image 1, intimate and deliberate, soft painted facial modeling and sharply inked jewelry. No other people, falling objects, monsters, lettering, text or modern elements.
```

## 修订记录

2026-12-26　按旧商品资料复核 60 张数字包装，更新 `BoxDisplay.gd`、`PackOpener.gd`、`PackDeal.gd`、`PackRevealCard.gd` 和 `ScreenMotion.gd` 的发牌、翻面与立体陈列说明。
