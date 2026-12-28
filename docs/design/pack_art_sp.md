# 五套预组与三套主题补充包的封绘依据

2026-12-26 核查。与[首批封绘](pack_art.md)沿用同一组陈列和看卡入口。八幅均为本项目新画，占 46 个主目录入口中的 S8、S9、S10、S11、S13 和 P1–P3；S12 在[首批封绘](pack_art.md)单列。标题、包装轮廓、铝膜、压边和短句由游戏绘制，不承诺复刻实物包装。未按单张卡图推定历史装箱、每盒牌表、罕贵率或产品版次。

## 名称、类型和可用范围

- [中文百科产品条目](https://www.newton.com.tw/wiki/%E6%B0%B8%E6%81%86%E4%B9%8B%E8%BC%AA)把 S8 至 S13 列为预组，按题材列出多个版本。S8 对应东瀛神话等主题，S9 有中国神话，S10 有水、火圣骸，S11 有飞马，S13 有火、水元气幻兽。表中的五个 S 标题取自所展示的画面。只将产品条目用作线索，卡片身份和小字依实印核对。S13 的产品编号在条目中另记为 SD，本页按明确印有 S13-A01、S13-A16 的原图标识，不据此判断 SD 对应关系。S12 另见[迪亚比露](pack_art.md)。
- 同一条目把 P1、P2、P3 列为主题补充包，依次为《三国猛将》《征天西游》《战皇策圣篇》。前两项的题名为二手资料，主题可与对应实卡互证。P3 另见[千骐官网新闻列表存档](https://web.archive.org/web/20191215220700/http://el.cncgcg.com/news.php?page=2)，第 32 号新闻标题中出现《战皇策圣篇》和 2015 年 6 月 23 日，列表标注的是 7 月 6 日，两者分别记录。S 与 P 均沿项目编号混抽，预组在界面上标明「项目混抽」。
- 数量按 Godot 4.7 初始化 [CardDatabase](../../data/cards/CardDatabase.gd) 后，取 `get_all_cards()` 内以「系列号加连字符」起始的记录，并按编号检查 `archive/<卡号>.webp`。分子是存在本地原图的编号数，分母是该前缀的库内记录数。两者都与历史实物张数无关。[扫描目录](../../data/cards/archive.json)仅收录部分批次，不能用它的键判断某张卡是否存在。S10 共七条，含照片异版。S11 有 21 条、S13 有 2 条相应原图缺失。下列二十张均有原图和牌库记录。

| 画题 | 封绘 | 实卡输入，按传入顺序 | 故事旁证 | 有图 / 库内 |
|---|---|---|---|---|
| S8 须佐之男 | [原件](art_sources/packs/s8.png) · [运行图](../../assets/illustrations/packs/s8.webp) | [S8-25](../../archive/S8-25.webp)、[S8-27](../../archive/S8-27.webp)、[S8-40](../../archive/S8-40.webp) | — | 141 / 141 |
| S9 刑天舞干戚 | [原件](art_sources/packs/s9.png) · [运行图](../../assets/illustrations/packs/s9.webp) | [S9-01](../../archive/S9-01.webp)、[S9-06](../../archive/S9-06.webp) | — | 133 / 133 |
| S10 海洋王后机 | [原件](art_sources/packs/s10.png) · [运行图](../../assets/illustrations/packs/s10.webp) | [S10-26](../../archive/S10-26.webp)、[S10-39](../../archive/S10-39.webp) | — | 7 / 7 |
| S11 天马骑士 | [原件](art_sources/packs/s11.png) · [运行图](../../assets/illustrations/packs/s11.webp) | [S11-A04](../../archive/S11-A04.webp)、[S11-A02](../../archive/S11-A02.webp) | [S11-A05](../../archive/S11-A05.webp) | 70 / 91 |
| S13 皇冠火鸟 | [原件](art_sources/packs/s13.png) · [运行图](../../assets/illustrations/packs/s13.webp) | [S13-A01](../../archive/S13-A01.webp)、[S13-A16](../../archive/S13-A16.webp) | — | 21 / 23 |
| P1 三国猛将 | [原件](art_sources/packs/p1.png) · [运行图](../../assets/illustrations/packs/p1.webp) | [P1-63](../../archive/P1-63.webp)、[P1-65](../../archive/P1-65.webp)、[P1-96](../../archive/P1-96.webp) | — | 104 / 104 |
| P2 征天西游 | [原件](art_sources/packs/p2.png) · [运行图](../../assets/illustrations/packs/p2.webp) | [P2-01](../../archive/P2-01.webp)、[P2-66](../../archive/P2-66.webp)、[P2-67](../../archive/P2-67.webp) | — | 100 / 100 |
| P3 战皇策圣篇 | [原件](art_sources/packs/p3.png) · [运行图](../../assets/illustrations/packs/p3.webp) | [P3-S13](../../archive/P3-S13.webp)、[P3-X04](../../archive/P3-X04.webp) | — | 83 / 83 |

## 构图与取舍

- **S8 须佐之男**　S8-25 的挑衅语气、肩上旋纹、金红珠串、腰间粗绳与蓝裤，配 S8-27 的深蓝鳞甲、金角、洪水和 S8-40 的剑格。画在出剑之前，主蛇首抵近，远处两首入雾，余首在画外。须佐之男手中剑的造型借十拳剑，原卡小字只点明此剑斩杀大蛇。未把它与 S8-39 天丛云混同。
- **S9 刑天舞干戚**　S9-01 引《山海经》，目、口落在胸腹。保留赤金胸甲、肩角、垂链与红绶，在一片逆光风沙里画他拧身舞斧。S9-06 的单面弧刃、尖刺和短柄保留，斧面不题字。卡底实印「猛志故常在」，按卡面保留「故」。
- **S10 海洋王后机**　S10-26 的银白面甲、青色眼光与弧形翼板，配 S10-39 的护盾和冰蓝纹样。让气泡凝在冰墙上，表达守护之意。合成动作来自封绘设计，未指定某位驾驶者或把两张卡绑定为专用组合。原图为桌面实拍，剔除拍照反光和桌布的影响。复核后下调构图，冠饰上方留出阳光和海水。
- **S11 天马骑士**　S11-A04 明说第三次诺斯罗普保卫战和撤离市民。取贝卡萨斯的银发、金甲、深色缰绳和飞马的金色面饰，回身望向 S11-A02 的悬空石都市。额外查 S11-A05，确认他战死后妻子索菲利娅重建天马之都。未据此判定战死发生在哪一次战役，也未让他使用 S11-A03 的家传精灵之枪。
- **S13 皇冠火鸟**　S13-A01 的冠喙、黑颈、白胸、双色飞羽与火焰龙卷采用鲜明描线。山脊借 S13-A16 的熔岩裂隙。把地面开裂和振翅放在同一幅图，是对火鸟小字的表现。未断定熔岩断层卡画的地点就是高热之山。
- **P1 三国猛将**　P1-63 的红披风、金冠长翎和方天画戟，配 P1-65 的红鬃、紫缰与金菱链。P1-96 卡文明列吕布和赤兔。画面取「渡水登山」中的渡水，时间和河谷由画稿设定。放大同号 PDF 看清原卡吕布无须，重绘清除初稿误加的胡须，再修正胸甲兽面。吕布小字写「背负」，赤兔写「疾走八百」，均与旧转录有别。
- **P2 征天西游**　P2-01 的兽首肩甲、金色弯月饰、红披风和棕毛，配 P2-66 的金色棍身。P2-67 提供山峰、飞瀑和树影。让齐天大圣破水而出是封绘构思。复核后下移头饰，并将近端由暗凹形修为实心的平面。水帘洞卡上印「东胜神州，傲来国海」，未以小说常见地名替换。
- **P3 战皇策圣篇**　P3-S13 的黑羽扇、红发带、额间黑点和墨绿色山岭，对照 P3-X04 的银甲、白发、蓝带和龙影。以「卧龙」与「八部天龙马」为双幅画题，用云气和留白分隔两个世界。未写相遇或对战。复核后下移肖像与龙首，为标题留出一段金色天光。

## 卡底实印对读

卡号链接指向实际用图。仅合并换行、统一标点，文字依原版保留。S10 两张只见原始照片。S13-A16 另查清单中同号的本地媒体备份 PDF。P3-S13 实印第二行首字作「干」。P3-X04 末句印「八部天龙马」，与卡名「八部天龙—白龙马」分开记录。

另核两张同主题器物卡，供区分造型和身份，不进入选览和绘图输入。

- [S8-39 天丛云](../../archive/S8-39.webp)　[同号 PDF](../../docs/cards/sources/feishu/attachments/KsGMbHpBaozcL4xXRzzcgLjUn8c_S8-39.pdf)　须佐之男从大蛇尾部取出的宝剑，三神器之一。
- [S11-A03 精灵之枪](../../archive/S11-A03.webp)　[同号 PDF](../../docs/cards/sources/feishu/attachments/H1TGbcoiBoWYMGx4aJec2H4dnKe_S11-A03.pdf)　天马家族世代相传的神器，相传是一位上古精灵王以飞马之魂熔入宇外秘金铸炼而成。


| 实卡 | 核对来源 | 底部小字 |
|---|---|---|
| [S8-25](../../archive/S8-25.webp) 须佐之男 | [PDF](../../docs/cards/sources/feishu/attachments/P7AMbZ7XwoXoVixn6mbcaNjCnMb_S8-25.pdf) | 哼，你就只有这点能耐？ |
| [S8-27](../../archive/S8-27.webp) 八岐大蛇 | [PDF](../../docs/cards/sources/feishu/attachments/VCCJbi6h0oQPx9xJuIScqhBun7f_S8-27.pdf) | 掌管洪水之力的魔兽，犹如八座山峰，八条山谷般巨大。 |
| [S8-40](../../archive/S8-40.webp) 十拳剑 | [PDF](../../docs/cards/sources/feishu/attachments/XGMkbgQ1GoEF9vxXHlacUgJ5nVv_S8-40.pdf) | 斩杀八岐大蛇的神剑。 |
| [S9-01](../../archive/S9-01.webp) 战神—刑天 | [PDF](../../docs/cards/sources/feishu/attachments/LT4zbNMF2ofToAxtGgLc3bO5nTe_S9-01.pdf) | 刑天与天帝争神，帝断其首，葬之常羊之山。乃刑天以乳为目，以脐为口，操干戚以舞。——《山海经》 |
| [S9-06](../../archive/S9-06.webp) 战神之斧 | [PDF](../../docs/cards/sources/feishu/attachments/B4fbbCLjKoVm51xL5NIcQVvPnWd_S9-06.pdf) | 刑天舞干戚，猛志故常在。 |
| [S10-26](../../archive/S10-26.webp) 海洋王后机—莎拉西娅 | 实物照片 | 遵循“守护一切”的理论所建造，可以增幅魔法力量的奇特圣骸。 |
| [S10-39](../../archive/S10-39.webp) 绝冷冰墙 | 实物照片 | 攻防结合的护盾，可冰冻一切来犯之敌。 |
| [S11-A04](../../archive/S11-A04.webp) 天马骑士—贝卡萨斯公爵 | [PDF](../../docs/cards/sources/feishu/attachments/OvCLb3Lh0ovCEWxWAq2cBVSgn8d_S11-A04.pdf) | 第三次诺斯罗普保卫战的英雄，带领天马骑士团为市民的撤离争取到宝贵的时间。 |
| [S11-A02](../../archive/S11-A02.webp) 天空之都—诺斯罗普 | [PDF](../../docs/cards/sources/feishu/attachments/JcTibN1Vbo1HbAxB7DzcSsM4nHd_S11-A02.pdf) | 悬空石上的都市，伊卡洛特共和国南部的贸易都市与军事屏障。 |
| [S11-A05](../../archive/S11-A05.webp) 飞马公爵—索菲利娅 | [PDF](../../docs/cards/sources/feishu/attachments/T3kqbhrwzoKsxvxfKGfc6gElnJc_S11-A05.pdf) | 贝卡萨斯勇武的妻子，在丈夫战死后肩负着重建天马之都的重任。 |
| [S13-A01](../../archive/S13-A01.webp) 皇冠火鸟 | [PDF](../../docs/cards/sources/feishu/attachments/JuBcbFDR6oOAv5xGBzgcARnQnwg_S13-A01.pdf) | 翱翔于高热之山上空的传说圣兽。振翅能够产生令大地震裂的热力飓风，必杀技——火焰龙卷。 |
| [S13-A16](../../archive/S13-A16.webp) 熔岩断层 | [PDF 清单](../cards/pdf_archive.json) S13/S13-A16.pdf | 震动是杀气，温度是敌意。 |
| [P1-63](../../archive/P1-63.webp) 天下无双—吕布 | [PDF](../../docs/cards/sources/feishu/attachments/ZTneb1pTboPVIUxfTjEcn1Ipn1g_P1-63.pdf) | 字奉先。背负方天画戟，骑赤兔马，久慕令名，封号“飞将”，勇猛天下无双！ |
| [P1-65](../../archive/P1-65.webp) 赤兔 | [PDF](../../docs/cards/sources/feishu/attachments/VMQwbTYkbol3YxxsHyHcycMwnlf_P1-65.pdf) | 董卓赐予吕布之坐骑，日行千里，疾走八百，渡水登山如履平地。 |
| [P1-96](../../archive/P1-96.webp) 人中吕布·马中赤兔 | [PDF](../../docs/cards/sources/feishu/attachments/JKZsb98IbotPAWxNCM0cN8Mwngd_P1-96.pdf) | 人中有吕布，马中有赤兔。 |
| [P2-01](../../archive/P2-01.webp) 齐天大圣-孙悟空 | [PDF](../../docs/cards/sources/feishu/attachments/EgHXbH4DqocOazx13GVcABB7nOE_P2-01.pdf) | 鸿蒙初辟原无姓，打破顽空须悟空。 |
| [P2-66](../../archive/P2-66.webp) 定海神针铁·如意金箍棒 | [PDF](../../docs/cards/sources/feishu/attachments/Q9A4bwxAPoKtGfxSuNqcxX03n7g_P2-66.pdf) | 如意金箍棒，重一万三千五百斤。 |
| [P2-67](../../archive/P2-67.webp) 花果山-水帘洞 | [PDF](../../docs/cards/sources/feishu/attachments/LZL4bwF5kotetGxLDFRcWFpKnzd_P2-67.pdf) | 东胜神州，傲来国海。花果山，水帘洞。 |
| [P3-S13](../../archive/P3-S13.webp) 绝略森罗—诸葛亮 | [PDF](../../docs/cards/sources/feishu/attachments/JFdcbBscWojompxCbElcFDIDnBh_P3-S13.pdf) | 字孔明，号卧龙。三顾茅庐始出山，蜀国之栋梁。奇谋洞干幽壑，算略定三分，智计无穷。龙蟠于野，终扶汉室天下。 |
| [P3-X04](../../archive/P3-X04.webp) 八部天龙—白龙马 | [PDF](../../docs/cards/sources/feishu/attachments/GAjDbRfOwow4zqxNq2AcPVFonQg_P3-X04.pdf) | 白龙马，本是西洋大海广晋龙王之子。违逆父命犯不孝之罪。幸得皈身皈法，皈我沙门，每日家亏你驮负圣僧来西，又亏你驮负全经去东。有功者加升职正果。为八部天龙马。 |

## 生成记录

内置 ImageGen 逐幅生成，透明背景关闭。先传上表的实卡原图，以公共段、一个半角空格和专用段组成提示词。复核修正仅传上一步原图和该次修正词。选定的 1024 × 1536 PNG 原样留存，按 [打包脚本](../../tools/pack_illustrations.sh) 的 packs 参数生成 640 × 960 WebP，Lanczos 缩放，质量 86，无裁剪。

### 公共段

```text
Adopt the user's supplied card paintings as references for one original narrative illustration, redrawn in the same distinctive graphic language. Reimagine the moment and camera angle; preserve the highly specific silhouettes, palette, line weight, brushwork, materials and sense of space of this early 2010s Chinese TCG. Paint only the artwork. A FULL-BLEED vertical 2:3 portrait, 1024 x 1536. Design a strong silhouette that reads at thumbnail size. Keep the faces, hands or core subject between 20% and 80% horizontally, 20% and 68% vertically. Fill all edges with painted atmosphere. Upper 18% and lower 25% are quieter continuations, without important detail, for later typography. Omit every label, title, word, letter, number, signature, watermark, frame, corner symbol, card layout, decorative border, interface and packaging. No technical diagrams, generic filigree, plastic 3D or glossy game icons.
```

### s8.png

```text
S8. Spray of the flood. Capture the electric second BEFORE the cut, at water level. Foreground left, the muscular bronze-skinned adult swordsman from image 1, turned three quarters to show his confident half-grin, strong brow and spiky swept-back chestnut hair with long strands. His exposed near shoulder bears the red spiral tattoo. Keep his thick gold bead necklace with red curved pendants, tawny waistcloth, knotted dark red rope, indigo trousers and wrist wraps. He plants one foot on the huge indigo coil, twists his torso and firmly grips ONE broad dark glinting sword across his body with both hands together. Image 3 defines its winged guard, wrapped hilt and heavy ice-blue steel blade. The tip points diagonally right past the leading serpent's fangs. An immense cobalt-blue serpent array from image 2 towers in the rain behind him, with tightly overlapping diamond scales, gleaming gold horns, yellow eyes, forked tongues, dark green belly plates. One enormous rearing head at upper right locks eyes with him. Two smaller heads in shadow, the rest of this eight-headed monster suggested offscreen through the mist. Warm amber break in the dark teal storm lights their opposed profiles. Concentrate white foam on one broken diagonal between the blade and largest head. A deep shadowy coil breaking blue water across the bottom. Deliberate painted scales and brush-rendered muscles from the supplied art. No wound or blood, no second sword, no collateral figures.
```

### s9.png

```text
S9. The dance of the indomitable war god. One gigantic, fantastical fully-armored guardian in the act of spinning an enormous bronze axe through an arc of wind atop a lonely mountain. The essential feature from image 1 is a single expressive face formed by his heroic red-gold torso itself. He has no head above the shoulders. Two fiercely luminous almond-shaped eyes exactly on his red pectoral armor, a strong ridged gold nose guard and a snarling sculpted mouth with fangs at the navel. There is only sky in the clean empty space between his asymmetrical horned and blade-like shoulder plates; a slight wisp of fire rises at the center. Two powerful red arms, blackened gold bracers with sharp spikes, small lengths of chain under the shoulders, layered bronze skirt armor over maroon cloth and red sashes snapping to one side. Strong three-quarter twisting pose, immense chest-face squarely visible in the center. One arm extends back into shadow with fist closed, the near gauntlet fully grips the single short handle. Image 2 defines the blade shape, a single deep crescent of weathered brass with dark bevels, broad chipped silver cutting edge and one triangular poll spike. Show that bold crescent axe foreshortened and sweeping through the left foreground, upright, never covering either eye. Low dramatic upward view into ochre dawn, one diagonal shaft of gold in the dark green cloudbank, rolling dust over umber crags. Bold sculptural brushstrokes, warm ochre, muted crimson, glints of white-hot gold, real patina. No letters or runes on axe. No humans, no visible injury, no blood, no wound, no detached parts, no helmet and absolutely no head on top.
```

### s10.png

```text
S10. The Ocean Queen machine, a guardian beneath the waves. Use only the painted subjects visible on the two supplied physical cards. Ignore their table, glare, typography and photograph texture. Tilt the viewpoint, looking slightly upward through deep ultramarine water. One single elegant aquatic mecha from image 1 turns three quarters to interpose herself between us and a luminous freezing current. Her tall ivory bifurcated crown frames a completely sealed silver and charcoal mask with a thin glowing turquoise visor. A straight pearl-white veillike armored headdress hangs to her shoulders. Preserve the narrow waist, elegant plated pale-silver torso, black under-armor, small shoulder plates, exposed articulated metal wrists, and single long fluted armored trunk below the hips. Two enormous *detached-looking* manta fin shields flank her body in place of conventional wings. Their silhouette and distinctive tip shape come from both references: curled porcelain white and pale lavender ridges tipped with thin copper-gold horns, descending to scalloped razor fins of blackened indigo. One of these shields now sweeps forward across the lower right. Her right metal hand rests against its inner edge, the other arm reaches behind. The ice wall of image 2 is forming between the two fins, a luminous cobalt field with thin symmetrical flowing white lines, visible only BELOW the breastplate, catching and freezing drifting bubbles. The framing is an iconic close-up with the mask, chest and fin tips dominant. Sunbeams from the water's surface angle sharply across the crown; spacious still blue depths and trails of bubbles, diffuse cold caustics, delicate blue-violet airbrush shading, dark underwater negative space. No human face, bare skin, hair, feathers, swords, human pilot, lettering, glyphs or other figures.
```

第 1 次复核修正

```text
Edit the supplied original vertical 2:3 underwater painting to give the character more space above her crown. Keep the elegant painted style, body, pearl crown, torso, cyan visor, arms, fin shields, white line motif, shading and colors exactly as painted. Recompose by shifting the WHOLE mecha and both large fin shields DOWN 16% of the canvas height without rotating, shrinking or altering her. Extend the sunbeams, clear blue sea and a few small bubbles above her, and let the dark blue tips of the fins continue out of frame below if needed. Top quarter of the canvas must be nothing except open underwater blue and sunlight. Her entire crown should now start a quarter of the way down; her eyes should be a third of the way down. Do not introduce anything else. Keep 1024 by 1536 portrait framing. No letters or symbols at any edge.
```

### s11.png

```text
S11. The last protective turn above the cloud city. Show one winged snow-white warhorse and its rider banking sharply away from the city and outward toward the sky, in close-up three-quarter profile moving from upper right to lower left. Preserve the forceful silver-haired duke of the first painting: adult, clean-shaven, cropped backswept hair, stern sea-green eyes and taut cheekbones. He looks back over his shoulder toward the distant floating citadel while pulling dark bridle reins across the horse's neck. Sculpted blue-steel forearm armor, embossed pewter upper arm, gold chest and olive-gold ribbons streaming behind. Both hands firmly closed around reins. The horse plunges forward through a break in the clouds, expressive dark eye and flared nostril, long flowing ivory mane, exactly the pointed leaf-shaped gold chamfron on its forehead and nose from reference 1. The horse itself has two broad white feathered wings growing just behind the shoulders. Strong diagonal of the near wing, a rim of gold on flight feathers; head, chest and folded forelegs clear, hindquarters outside the frame. Keep rider and horse heads large and visually distinct. Reference 2 defines the small sunlit city high in the distant sky at right, suspended on its sheer stone island, arched gallery in the cliff, banks of greenery, elegant flared towers and floating segmented circular arcs. Two tiny distant silhouettes of winged cavalry between the cliffs and the storm. Pale cerulean blue sky, bright white clouds, violet shadows, warm sunlight, delicate feathery hatching and painterly atmospheric depth of the original. Ignore the rainbow glare from the physical card foil. No visible enemy, weapon, text, human wings, unicorn horn or graphic marks.
```

### s13.png

```text
S13. Whirlwind above the mountain of heat. One Crown Firebird from image 1 banks in a plunging spiral toward us, leading with its crown and fierce gaze, the wings at contrasting angles. A bold compact body in a new three-quarter dive. Preserve its angular three-pointed yellow crown and beak in one shape, narrow black mask and bright eye, flared black-and-red neck ruff, long white feathered throat, white breast, golden folded talons with black hooks and red-tipped white tail plumes. Red-orange flame growing directly out of the crown streams backward in a single elegant S-shape. Two huge outspread wings have sharply inked rows of white inner feathers grading into scarlet, orange and yellow primaries, clean and legible right down to the tips. It beats its wings just as its fire tornado takes shape. One great broken spiral of scarlet and marigold wraps behind the body, leaving clear open space around the face. Image 2 is only the landscape reference for glowing orange fissures opening between the dark dramatic slabs of a volcanic ridge in the far distance below. Match the first card's charming graphic 2D anime creature art precisely: assertive fine black outer line, hard-edged shapes with a few soft cel shadows, saturated golden yellow, coral and red over airy sky blue, plenty of pale sky highlights. Keep the upper fifth of the sky spacious and cloud-streaked. Quiet low-contrast violet ridge in the bottom quarter. No other creatures, human, literal crowns of metal, reptile features, logo shapes, typography or textured feathers.
```

### p1.png

```text
P1. Flying General Lü Bu and Red Hare crossing a river at sunrise. One vivid instant of irresistible speed, seen from just in front of the horse at the waterline. Compose a striking double portrait along a diagonal: an almost frontal close-up of the fierce vermilion stallion in the center-right, nostrils flaring, ears forward, water spraying from his forelegs; the intense face and upper body of his adult rider crouching low at center-left almost alongside the horse's streaming mane. Hard, sharp Chinese brush rendering and rich hand-painted shadow. Use image 1 for the dark-haired general's angled brows, narrow goatee, gilded crown with two tall bent red-gold pheasant plumes, blue gemstones, white sleeves, brilliant gilt animal-mask armor and massive gold-edged shoulders. One lacquered polearm carried diagonally behind his shoulders, its long straight central spearhead with a crescent blade on each side rising on the right. His free fist grips the reins. Use image 2 for the breathing, intensely red horse, long red mane darkening in shadow, purple bridle and articulated gold diamond-shaped rein links. Use image 3 for the binding of the armor and great crimson cape. Paint the wind-blown cape as one sweeping vermilion shape across the background. Behind it the low, distant dark mountains are hazy violet against a quiet amber sky. Red and purple water dissolving into darkness in the bottom quarter. Both faces just above the horizontal middle. No blood or wounds. Only this one rider and horse; no armies, flags or other figures, no text or marks, no wings.
```

第 1 次复核修正

```text
Make a minimal localized correction to this original 2:3 fantasy painting. Preserve the dimensions, horse, cape, pose, weapon, hands, red-and-gold palette, helmet, armored details and composition exactly. Correct ONLY the black facial hair on the small face of the rider at center-left, just under his gilded crown. He is a youthful adult, completely CLEAN-SHAVEN, with a sharp jaw line, narrow chin, stern handsome cheekbones, set mouth and narrowed, intelligent eyes. Remove his moustache and goatee completely, leaving a smooth upper lip and bare chin. Keep his black eyebrows and black hair at the sides. Everything else unchanged. No text.
```

第 2 次复核修正

```text
Edit the first artwork ONLY the small gold chest medallion directly under the red bow fastening the general's cape, located at x=40%, y=46% of the image. It has an accidental human mouth embedded inside the medallion. Replace the entire medallion with a fully gilded WILD LION'S MASK ornament, snarling with four long feline fangs, broad stylized curled feline nose and fierce golden relief eyes. The ornament should be exactly like the fierce all-metal lion face already visible on the horse's breastplate at lower right. No human mouth, flesh or second human face inside the chest ornament. Every visible surface of this ornament must be gold. The man's face above the bow is PERFECT; leave it precisely as it is, youthful, stern and fully clean-shaven. Preserve absolutely everything else including background, water, horse, details, reins, hand grips, colors, armor, lighting, head, eyes, pose and full 2:3 framing. Do not crop or add words.
```

### p2.png

```text
P2. An unexpected clear blue morning among the waterfalls. A single muscular monkey warrior from reference 1 vaults out through a huge split in the curtain of water on the mountains of reference 3. His orange-brown fur, narrowed amber eyes, bare simian muzzle with sharp teeth, bristling swept hair and tiny upright gold crescent crest define the most important face, centered a third of the way down. Keep the carved crimson beast-face pauldron on one shoulder, studded red bracer, golden latticework tassets, garnet trousers and torn scarlet cape whipping into one simple curved shape behind him. A NEW daring view from below as he twists in mid-air with one bent knee close to his chest and the other leg trailing through the foam. His two hands, visibly and naturally gripping, are widely spaced along ONE perfectly straight golden cylindrical staff slanting from distant upper right to near lower left. Make the extreme foreshortening and the round blunt rod tip dramatic. Use the gilt casting and warm orange reflected light of the giant weapon in reference 2. Do not include a dragon. A breach in vertical columns of pure white water reveals verdant karst spires, bright sunlit yellow-green pine trees along their faces and spacious sky-blue gaps like image 3. Lower field fades into blue-green depths of spray. Strong solemn brush-painted simian portrait and intricate armor highlights against the cool landscape, with only a few graphic flecks of water. No text or runes on the staff, no headband, no opponent or additional people, no flames in the sky.
```

第 1 次复核修正

```text
Adjust the framing and staff tip only, retaining the 2:3 portrait, 1024 by 1536. Shift the entire monkey warrior and his staff DOWN by about 9 percent of the height so that the gold crescent at the top of his head is one fifth of the way down and his eyes are a bit over a third of the way down. Continue space above into sunny sky and gentle white clouds. Preserve the expression, hands, limbs, pose, red cape and shoulder armor, blue mountain waterfalls and warm painterly palette. The foreshortened end of the staff in the lower left should visibly be solid gold, with a flat capped golden face, never a hollow opening. It can extend slightly out of frame. Do not add letters, symbols, people, borders or change any other details.
```

### p3.png

```text
P3. Two tales of dragons, two DIFFERENT places and times. Create one iconic diagonal double portrait in a lyrical Chinese ink and watercolor tradition. Let a flowing arc of ivory mist and black ink spatters separate the portraits, no lines or frames. Foreground left: the adult strategist from image 1 in a striking leftward three-quarter profile, level intelligent gaze, tiny dark mark centered above the brows, black hair tied into a bun with a white tie, two thin red ribbons and swept pointed locks, black high collar, white sleeves, gilt-edged ochre shoulder cloak and black chest armor. A large black feather fan is lifted across his chest; the hand is concealed behind it. His world is pale jade crags, trees and drifting mist painted in ink wash beneath him. Upper right, facing out to the RIGHT and completely apart, a second portrait of the pale, white-haired adult dragon prince from image 2. His dramatically upswept white hair catches the warm light. Silver scale armor, ridged dragon-head pauldron, blue trailing ribbons and a short glint of a silver spear. High in his own gold-and-ivory field of ink the faint coiling white dragon head with a red eye from reference 2 is visible behind him. No action between these two characters and no shared setting. Their faces form a strong black-white diagonal in the central 50 percent. Keep cel-sharp expressions, painted metalwork and textile edges of these two source cards against expressive airy watercolor mountains. Deep peacock green fading into quiet ink mountains in the lower quarter, pale honey sky at top. No floating orb, calligraphy, seal, stamp, characters, lettered marks, labels, borders or visible additional hands.
```

第 1 次复核修正

```text
Edit the provided original 2:3 Chinese watercolor double portrait. Preserve the faces, hair, winged locks, black fan, scale armor, shoulder plates, ribbons, swirling mist, dragon, mountains, spacing between faces, color and brushwork. Make only a vertical framing adjustment: translate the ENTIRE painted scene downward by 14 percent of the 1536-pixel height. Continue the soft warm golden clouds above the silver dragon and the white-haired man, with spacious plain yellow wash in the top sixth. The dragon's red eye should now be approximately a quarter of the way down and the white-haired figure's eyes approximately a third of the way down. The dark-haired figure's eyes should be just below mid-height. Keep some mountains below the dark-haired figure. Do not shrink, distort, add any white border or introduce any new figure. The full-bleed portrait remains 1024 by 1536. No text, stamps or marks.
```

## 修订记录

2026-12-26　结合实卡检查预组与主题补充包的画面身份和题名。对应 `PackCatalog.gd` 和 `illustration_cast.json`。
