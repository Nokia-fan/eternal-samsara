# 八套界面主题徽章

这组徽章用于快速辨认主大厅和设置页的八套主题。名称与顺序来自 [UITheme.gd](../../core/UITheme.gd)，意象参考[总设计文档](gdd_master.md)与[世界观资料](../worldview/lore_and_factions.md)。每枚都用金属镶边与彩色珐琅，缩小后可通过外轮廓区分。图案为本项目创作，不代表官方阵营标志，也不改变实卡和对战规则。

| 主题 | 透明原稿 | 辨识特征 |
| --- | --- | --- |
| 映界星穹 | [samsara.png](art_sources/crests/samsara.png) | 钴蓝圆环、斜向轨道和青碧星心 |
| 鬼莲小队 | [rebel.png](art_sources/crests/rebel.png) | 朱红花瓣围绕琥珀焰心 |
| 希望圣域 | [sanctuary.png](art_sources/crests/sanctuary.png) | 象牙白羽翼环抱天蓝晶石 |
| 星武装机 | [mecha.png](art_sources/crests/mecha.png) | 红白机翼、深蓝机身与青色反应堆 |
| 罗尼亚 | [ronia.svg](../../assets/ui/hall/ronia.svg) | 弯月、紫羽、红花和星芒 |
| 执刃 | [blades.svg](../../assets/ui/hall/blades.svg) | 环形断刃、莲叶和竖向金刃 |
| 元气幻兽 | [genki.png](art_sources/crests/genki.png) | 红白斑点菌帽、米白垂耳狗与绿叶 |
| 幻典战灵 | [phantom.png](art_sources/crests/phantom.png) | 双轴卷、粉红电路与紫色四芒星 |

## 文件与验收

罗尼亚与执刃使用 224 × 224 画布的 SVG，由 [Illustration](../../scenes/Illustration.gd) 预载。下列像素统计与生成过程只涉及首批六张位图。

六张位图原稿均为 1254 × 1254 的 8 位 RGBA PNG，保留生成器输出的原始尺寸和透明通道。使用时等比缩放，四周预留控件内边距。请勿对原稿做自动裁边，避免改变六枚徽章间的相对比例。

逐张提取 Alpha 通道后，完全透明像素占比为 44.10% 至 64.54%，画布四边的最大 Alpha 为 1/255。用 Chromium 在深蓝底上以 100、64、32 像素显示，并在浅灰底上以 56 像素复核。64 像素时可分辨星轨的镂空、莲瓣、圣域的羽翼和光环、机甲的折角、蘑菇狗的菌帽和幻想阅读器的卷轴。

## 生成记录

初稿使用内置 `image_gen`，每张单独调用一次，参数为 `transparent_background=true`。初稿不使用参考图。每条完整提示词由下方的统一开头、对应图案段落和统一结尾组成，段落之间各插入一个换行。后三张还需接着执行[卡面复核后的调整](#卡面复核后的调整)。

### 统一开头

```text
Create ONE original premium fantasy trading-card game GUI insignia. A standalone die-cut cloisonné jewel, square 1024x1024 transparent PNG, orthographic front elevation. No surrounding medallion or background. Centered, bold, symmetrical, the silhouette fills about 84% of the square, fully visible including every tip. Broad, clean, sculpted inlaid enamel color fields, medium-width raised antique-gold bevels with crisp champagne highlights along upper left edges, subtle dark bronze recesses, sparing facets, precise hand-painted game icon finish. Silhouette and palette must read instantly at 64 px on dark navy. Elegant and distilled with just a handful of large shapes, no dense filigree or tiny markings.
```

### 星轨仪轮 `samsara`

```text
Design the Celestial Wheel: a circular openwork celestial instrument, ONE thick circular ring in deep sapphire-blue enamel edged in old gold, crossed by ONE thin gold elliptical orbit tilted from lower left to upper right. A bold four-pointed gold compass star joins the ring at the cardinal points. Bright faceted turquoise diamond set at its center. Generous clearly transparent negative spaces separating the star from the wheel. Cobalt and cyan are rich and saturated.
```

### 赤焰莲花 `rebel`

```text
Design the Ember Lotus: a single rising lotus blossom silhouette with five large pointed petals like scarlet flames. A tall vermilion center petal, two curling crimson petals raised at the sides, two rich red low petals opening outward, all bound together around one faceted blazing amber teardrop core. Triangular gaps between the curled petals show transparency. Strong red and fiery orange, just a hint of shaded oxblood, elegant and fierce.
```

### 圣域双翼 `sanctuary`

```text
Design the Sanctuary Wings: a pair of pure ivory enamel angel wings curving upwards like cupped hands around a suspended, faceted sky-blue elongated diamond. Three broad sculpted feathers per wing point gracefully upward, carved in a single sweeping curve on each side. A thin horizontal gold halo is joined to the wings above the diamond. Light pearl white and dawn blue. Generous transparent spaces between the gem, feathers and halo.
```

### 初稿 · 钛钢铁翼 `mecha`

```text
Design the Electrosteel Falcon: a sharp angular mecha delta insignia pointing DOWN, made of mirrored swept-back titanium wing blades and a central carbon-black triangular reactor plate inset with one bright cyan triangular prism. Two chunky geometric metal fins on each side. Saturated electric cyan enamel racing stripes set in gunmetal titanium. Dark blue steel with a few golden bevels, small amber accent. Bold lightning-fast silhouette with open V-shaped cutouts, no feathers, no birds, no heads.
```

### 初稿 · 翡翠灵鹿 `genki`

```text
Design the Jade Guardian: a single frontal heraldic forest stag mask with a slender tapered muzzle, leaf-shaped ears and two gracefully branching antlers sweeping up and out, two points on each side. The mask consists of a few broad emerald-green and mint jade enamel facets, bright amber eyes and one amber lozenge set in the forehead. Gold-lined antlers curve like unfurling leaves. Friendly and noble, a fresh green jewel-like spirit of nature, generous air between the antlers.
```

### 初稿 · 星芒秘典 `phantom`

```text
Design the Astral Grimoire: a broad open magical book seen straight on, pages fanning upwards in violet and lavender enamel, a rich purple leather binding traced with polished gold, a small gold bookmark dropping straight down from the spine. One large elongated four-pointed amethyst star rises from the central fold, catching a pale lilac highlight. Strong open-book silhouette with clearly transparent air above the fanned pages. Deep saturated violet-purple dominates. No writing or symbols on the pages.
```

### 统一结尾

```text
The outside and every open cutout of the insignia must be actual transparent alpha. Strictly no ground shadow, glow outside the silhouette, loose particles, fake checkerboard, colored backdrop, scenery, outer frame, ribbon banner, letters, words, numerals, watermark or existing logos.
```

### 卡面复核后的调整

前三张沿用初稿。以下三张在初稿上再次调用内置 `image_gen`，仍将统一开头、对应调整段和统一结尾各用一个换行拼接。参考顺序按编号列出。调整稿只借用卡面识别特征，色彩取舍与徽章轮廓属于项目设计。

#### mecha

图 1 为本主题初稿，后续输入依次为 [M8-03](../../archive/M8-03.webp)、[M8-04](../../archive/M8-04.webp)、[M8-06](../../archive/M8-06.webp)。

```text
Image 1 is the icon to recolor selectively. Preserve its exact downward delta shape, angular wing blades, polished raised gold edging, cyan triangular reactor, cyan lightning channels, amber notch and dark navy titanium. Images 2, 3 and 4 are color references from the project's own pilot, crimson mech and winged flying form respectively. Replace the large light gray steel planes of the topmost wing blades alone with glossy, bold lacquered crimson red paired with slim bright ivory panels. Leave the lower small paired blades silver. Keep the original icon perfectly symmetrical, sharp and restrained. No pilot, faces, words, card border, text or extra elements from the reference images.
```

#### genki

图 1 为本主题初稿，后续输入依次为 [M10-47](../../archive/M10-47.webp)。

```text
Image 1 is the icon to redesign. Keep only its dimensional cloisonné enamel technique, brush finish, antique golden raised borders and some emerald green accents. Completely remove the stag and every antler. Image 2 is the project-provided print reference for the motif: a cute cream-colored dog with a raspberry red cap dotted white and low floppy ears with soft pink insides. Design an original front-facing dog-head jewel wearing a red mushroom cap with large round ivory white spots. Distilled, friendly and brave expression, big sparkling dark teal eyes, little dark rosy triangle nose on muzzle and two tiny pale canine teeth. Two simple bright green leaf shapes form a V directly underneath the chin and complete the crest. No neck, body, bones or sticks. Use large simple shapes readable at small sizes. Ignore all ornament and text on the print. Do not reproduce a card or its frame.
```

#### phantom

图 1 为本主题初稿，后续输入依次为 [M8-74](../../archive/M8-74.webp)、[M8-18](../../archive/M8-18.webp)。

```text
Image 1 is the icon to redesign. Keep the rich violet enamel, polished raised gold edging, jewel finish and large four-pointed amethyst star. Completely replace the book with a single unrolled horizontal Chinese handscroll, pale ivory parchment inset between two symmetrical cylindrical vertical violet-and-gold rollers. Image 2 is the project-provided scroll reference for the shape, red circuitry and high-tech mood, not text. Image 3 is the project-provided visual reference for rose-pink energy. Inside the luminous ivory parchment, draw only a very few bold, symmetrical coral pink circuit traces inlaid on both sides, pointing to one large faceted violet four-pointed star overlapping the scroll's center with top point rising above it. Present one simple icon, clearly recognizable at small sizes. No human, writing, calligraphy, card or book pages, no extra shapes.
```

## 修订记录

2026-12-27　为区分新增的两组独立主题，在 [大厅图形目录](../../assets/ui/hall/)补充弯月和断刃徽章。

2026-12-26　按 [UITheme.gd](../../core/UITheme.gd) 的六套配色补齐独立徽章，方便在小尺寸主题选择区识别。

2026-12-26　对照[卡面复核表](../worldview/art_card_research.md)，用蘑菇狗替换鹿首，将书本改为幻想阅读器造型，机翼按星武驾驶服与飞行形态补红白配色。
