"use strict";

(() => {
  const PAGE_SIZE = window.innerWidth < 760 ? 24 : 48;
  const state = {
    catalog: [],
    page: 1,
    filtered: [],
    selected: null,
  };

  const el = (id) => document.getElementById(id);
  const detailPages = new Set(JSON.parse(el("detail-ids")?.textContent || "[]"));
  const normalize = (value) =>
    String(value || "")
      .toLocaleLowerCase("zh-CN")
      .replace(/[\s，。；：、"'「」『』【】\[\]()（）·—\-_/]+/g, "");

  function displayName(item) {
    return item.name && item.name !== item.id ? item.name : item.id;
  }

  const compareId = (a, b) => {
    const aa = String(a.id).match(/^([A-Za-z0-9]+?)-([A-Za-z]*)(\d+)(.*)$/);
    const bb = String(b.id).match(/^([A-Za-z0-9]+?)-([A-Za-z]*)(\d+)(.*)$/);
    if (!aa || !bb) return String(a.id).localeCompare(String(b.id), "zh-CN");
    return (
      aa[1].localeCompare(bb[1]) ||
      aa[2].localeCompare(bb[2]) ||
      Number(aa[3]) - Number(bb[3]) ||
      aa[4].localeCompare(bb[4])
    );
  };

  function compareItems(a, b) {
    const order = el("sort-order") ? el("sort-order").value : "id";
    if (order === "name") {
      return (
        displayName(a).localeCompare(displayName(b), "zh-CN") || compareId(a, b)
      );
    }
    if (order === "series") {
      return (
        String(a.series).localeCompare(String(b.series), "zh-CN") ||
        compareId(a, b)
      );
    }
    if (order === "ap-desc") {
      const aa = a.ap !== null && a.ap !== undefined ? Number(a.ap) : -1;
      const bb = b.ap !== null && b.ap !== undefined ? Number(b.ap) : -1;
      return bb - aa || compareId(a, b);
    }
    return compareId(a, b);
  }

  function fillSelect(select, values, firstLabel) {
    const current = select.value;
    select.replaceChildren(new Option(firstLabel, ""));
    values
      .filter(Boolean)
      .sort((a, b) => String(a).localeCompare(String(b), "zh-CN"))
      .forEach((value) => {
        select.add(new Option(value, value));
      });
    select.value = values.includes(current) ? current : "";
  }

  function fillSeriesSelect(select, source) {
    const current = select.value;
    const counts = new Map();
    source.forEach((item) => {
      if (!item.series) return;
      counts.set(item.series, (counts.get(item.series) || 0) + 1);
    });
    const seriesKeys = Array.from(counts.keys());
    const naturalSeriesSort = (a, b) => {
      const am = a.match(/^([A-Za-z]+)(\d*)$/);
      const bm = b.match(/^([A-Za-z]+)(\d*)$/);
      if (am && bm && am[1] === bm[1]) {
        return Number(am[2] || 0) - Number(bm[2] || 0);
      }
      return a.localeCompare(b, "zh-CN");
    };
    const groups = [
      {
        label: "早期经典系列（SA / WD / AS / DF / FH / QX / KS / MR / GT）",
        match: (s) => ["SA", "WD", "AS", "DF", "FH", "QX", "KS", "MR", "GT"].includes(s),
      },
      { label: "主系列扩展包（M1–M14）", match: (s) => /^M\d+$/.test(s) },
      { label: "核心世代包（G）", match: (s) => /^G\d+$/.test(s) },
      {
        label: "主题预组与特别包（S / ST / SD / SS / SX / SF）",
        match: (s) => /^S\d+$/.test(s) || /^ST\d*$/.test(s) || ["SD", "SS", "SX", "SF", "SL"].includes(s),
      },
      { label: "特典、活动与限定（P / SP / 其他）", match: () => true },
    ];
    select.replaceChildren(new Option("全部系列（" + source.length + "）", ""));
    const used = new Set();
    groups.forEach((group) => {
      const members = seriesKeys
        .filter((s) => !used.has(s) && group.match(s))
        .sort(naturalSeriesSort);
      if (!members.length) return;
      const optgroup = document.createElement("optgroup");
      optgroup.label = group.label;
      members.forEach((s) => {
        used.add(s);
        optgroup.append(new Option(s + "（" + counts.get(s) + "）", s));
      });
      select.append(optgroup);
    });
    select.value = counts.has(current) ? current : "";
  }

  function syncUrl() {
    const params = new URLSearchParams();
    const q = el("query").value.trim();
    const series = el("series-filter").value;
    const type = el("type-filter").value;
    const element = el("element-filter").value;
    const trait = el("trait-filter").value;
    const textStatus = el("text-filter").value;
    const sort = el("sort-order").value;
    if (q) params.set("q", q);
    if (series) params.set("series", series);
    if (type) params.set("type", type);
    if (element) params.set("element", element);
    if (trait) params.set("trait", trait);
    if (textStatus) params.set("status", textStatus);
    if (sort && sort !== "id") params.set("sort", sort);
    if (state.selected) params.set("card", state.selected.id);
    const qs = params.toString();
    window.history.replaceState(null, "", window.location.pathname + (qs ? "?" + qs : ""));
  }

  function buildSearchIndex(item) {
    const parts = [
      item.id,
      item.printed_id,
      item.name,
      item.series,
      item.type,
      item.element,
      item.rarity,
      (item.traits || []).join(" "),
      (item.keywords || []).join(" "),
      (item.skills || []).map((sk) => (sk.kind || "") + " " + (sk.text || "")).join(" "),
      item.flavor,
      item.note,
      item.review,
      item.deck_restriction,
      item.printed_stats,
      item.ocr_text,
    ];
    return normalize(parts.filter(Boolean).join(" "));
  }

  function setCounts() {
    const total = state.catalog.length;
    el("record-count").textContent = total.toLocaleString("zh-CN");
    const seriesCount = new Set(state.catalog.map((item) => item.series)).size;
    const pureArtCount = state.catalog.filter((item) => item.data_status === "missing").length;
    el("scope-note").textContent =
      seriesCount + " 个系列 · 含纯插画 " + pureArtCount + " 张";
    const viewNote = el("view-note");
    if (viewNote) {
      viewNote.textContent =
        "统一收录全部 " +
        seriesCount +
        " 个系列、" +
        total.toLocaleString("zh-CN") +
        " 张卡牌，支持按卡名、卡号、效果、特征与系列检索。点开任一卡面可查看分段后的关键词、技能、特征与底部小字；核字请打开完整原图。";
    }
  }

  function getFiltered() {
    const q = normalize(el("query").value);
    const series = el("series-filter").value;
    const type = el("type-filter").value;
    const element = el("element-filter").value;
    const trait = el("trait-filter").value;
    const textStatus = el("text-filter").value;
    return state.catalog
      .filter((item) => {
        if (series && item.series !== series) return false;
        if (type && item.type !== type) return false;
        if (element && !(String(item.element || "").split(/\s+/).includes(element))) return false;
        if (trait && !(item.traits || []).includes(trait)) return false;
        if (textStatus && item.data_status !== textStatus) return false;
        if (!q) return true;
        return (item._search || normalize(item.search_text)).includes(q);
      })
      .sort(compareItems);
  }

  function createPill(text, className) {
    const pill = document.createElement("span");
    pill.className = "meta-pill" + (className ? " " + className : "");
    pill.textContent = text;
    return pill;
  }

  function statusPill(item) {
    const pill = document.createElement("span");
    pill.className = "status-pill";
    if (item.data_status === "verified") {
      pill.textContent = "已校";
    } else if (item.data_status === "reviewed") {
      pill.classList.add("review");
      pill.textContent = "已核";
    } else if (item.data_status === "missing") {
      pill.classList.add("review");
      pill.textContent = "插画";
    } else {
      pill.classList.add("ocr");
      pill.textContent = "识别";
    }
    return pill;
  }

  function selectCard(item, options) {
    if (!item) {
      state.selected = null;
      renderDetail(null);
      document.querySelectorAll(".result-card.is-selected").forEach((node) => {
        node.classList.remove("is-selected");
        const btn = node.querySelector("button");
        if (btn) btn.setAttribute("aria-pressed", "false");
      });
      if (!options || !options.skipUrl) syncUrl();
      return;
    }
    state.selected = item;
    renderDetail(item);
    document.querySelectorAll(".result-card").forEach((node) => {
      const active = node.dataset.cardId === item.id;
      node.classList.toggle("is-selected", active);
      const btn = node.querySelector("button");
      if (btn) btn.setAttribute("aria-pressed", String(active));
    });
    if (!options || !options.skipUrl) syncUrl();
  }

  function makeCard(item) {
    const article = document.createElement("article");
    const isSelected = state.selected && state.selected.id === item.id;
    article.className = "result-card" + (isSelected ? " is-selected" : "");
    article.dataset.cardId = item.id;
    const button = document.createElement("button");
    button.type = "button";
    const nameText = displayName(item);
    button.setAttribute("aria-label", item.id + " " + nameText + "，查看详情");
    button.setAttribute("aria-pressed", String(Boolean(isSelected)));
    const imageWrap = document.createElement("div");
    imageWrap.className = "card-art-wrap";
    if (item.image) {
      const image = document.createElement("img");
      image.className = "card-art";
      image.src = item.thumb || item.image;
      image.alt = item.id + " 卡面";
      image.loading = "lazy";
      image.decoding = "async";
      imageWrap.append(image);
    } else {
      const empty = document.createElement("div");
      empty.className = "card-art-empty";
      empty.textContent = "暂无卡图\n" + item.id;
      imageWrap.append(empty);
    }
    const summary = document.createElement("div");
    summary.className = "card-summary";
    const topline = document.createElement("div");
    topline.className = "card-topline";
    const id = document.createElement("span");
    id.className = "card-id";
    id.textContent = item.id;
    topline.append(id, statusPill(item));
    const name = document.createElement("h3");
    name.className = "card-name";
    name.textContent = nameText;
    const meta = document.createElement("div");
    meta.className = "card-meta";
    if (item.type) meta.append(createPill(item.type));
    if (item.element) meta.append(createPill(item.element, "element"));
    if (
      item.ap !== null &&
      item.ap !== undefined &&
      item.dp !== null &&
      item.dp !== undefined
    ) {
      meta.append(createPill(String(item.ap) + " / " + String(item.dp)));
    }
    summary.append(topline, name, meta);
    button.append(imageWrap, summary);
    article.append(button);
    return article;
  }

  function skillKindClass(kind) {
    if (kind.startsWith("触发")) return "kind-trigger";
    if (kind.startsWith("起动")) return "kind-activate";
    if (kind.startsWith("自动")) return "kind-auto";
    if (kind.startsWith("规则")) return "kind-rule";
    if (kind.startsWith("灵石")) return "kind-stone";
    return "";
  }

  function addTraitSection(parent, traits) {
    const section = document.createElement("section");
    section.className = "detail-section";
    const heading = document.createElement("h3");
    heading.textContent = "特征";
    section.append(heading);
    if (!traits || !traits.length) {
      const empty = document.createElement("p");
      empty.className = "detail-empty";
      empty.textContent = "无";
      section.append(empty);
    } else {
      const list = document.createElement("div");
      list.className = "trait-list";
      traits.forEach((trait) => {
        const chip = document.createElement("button");
        chip.type = "button";
        chip.className = "trait-chip";
        chip.textContent = trait;
        chip.title = "点击筛选特征「" + trait + "」";
        chip.addEventListener("click", () => {
          el("trait-filter").value = trait;
          state.page = 1;
          render();
          syncUrl();
        });
        list.append(chip);
      });
      section.append(list);
    }
    parent.append(section);
  }

  const MANA_ORB_CLASS = {
    火: "el-fire",
    水: "el-water",
    风: "el-wind",
    地: "el-earth",
    光: "el-light",
    暗: "el-dark",
    无: "el-neutral",
  };

  function appendRichText(parent, text) {
    const raw = String(text || "");
    const re = /\[(火|水|风|地|光|暗|无)(\d{1,2}|X)\]/g;
    let last = 0;
    let match;
    while ((match = re.exec(raw)) !== null) {
      if (match.index > last) {
        parent.append(document.createTextNode(raw.slice(last, match.index)));
      }
      const orb = document.createElement("span");
      orb.className = "mana-orb " + (MANA_ORB_CLASS[match[1]] || "el-neutral");
      orb.textContent = match[2];
      orb.title = match[1] + "属性 " + match[2];
      orb.setAttribute("aria-label", match[1] + match[2]);
      parent.append(orb);
      last = match.index + match[0].length;
    }
    if (last < raw.length) {
      parent.append(document.createTextNode(raw.slice(last)));
    }
  }

  function addKeywordSection(parent, keywords) {
    if (!keywords || !keywords.length) return;
    const section = document.createElement("section");
    section.className = "detail-section";
    const heading = document.createElement("h3");
    heading.textContent = "关键词与限制";
    const list = document.createElement("div");
    list.className = "keyword-list";
    keywords.forEach((kw) => {
      const chip = document.createElement("span");
      chip.className = "keyword-chip";
      appendRichText(chip, kw);
      list.append(chip);
    });
    section.append(heading, list);
    parent.append(section);
  }

  function addSkillSection(parent, skills) {
    if (!skills || !skills.length) return;
    const section = document.createElement("section");
    section.className = "detail-section";
    const heading = document.createElement("h3");
    heading.textContent = "技能与效果";
    const list = document.createElement("div");
    list.className = "skill-list";
    skills.forEach((sk) => {
      const item = document.createElement("div");
      item.className = "skill-item";
      const badge = document.createElement("span");
      badge.className = "skill-kind " + skillKindClass(sk.kind || "");
      badge.textContent = sk.kind || "效果";
      const text = document.createElement("p");
      appendRichText(text, sk.text || "");
      item.append(badge, text);
      list.append(item);
    });
    section.append(heading, list);
    parent.append(section);
  }

  function addFlavorBlock(parent, flavor) {
    if (!flavor) return;
    const block = document.createElement("div");
    block.className = "flavor-block";
    block.textContent = flavor;
    parent.append(block);
  }

  function addRawOcrDetails(parent, ocrText, source) {
    if (!ocrText && !source) return;
    const details = document.createElement("details");
    details.className = "raw-ocr-details";
    const summary = document.createElement("summary");
    summary.textContent = "原始识别文本与来源（供核对）";
    details.append(summary);
    if (ocrText) {
      const pre = document.createElement("pre");
      pre.textContent = ocrText;
      details.append(pre);
    }
    if (source) {
      const subtle = document.createElement("p");
      subtle.className = "subtle";
      subtle.textContent = "来源：" + source;
      details.append(subtle);
    }
    parent.append(details);
  }

  function addSimpleSection(parent, title, text, className) {
    if (!text) return;
    const section = document.createElement("section");
    section.className = "detail-section" + (className ? " " + className : "");
    const heading = document.createElement("h3");
    heading.textContent = title;
    const paragraph = document.createElement("p");
    paragraph.textContent = text;
    section.append(heading, paragraph);
    parent.append(section);
  }

  function flashButton(button, doneText) {
    const original = button.textContent;
    button.textContent = doneText;
    button.disabled = true;
    window.setTimeout(() => {
      button.textContent = original;
      button.disabled = false;
    }, 1400);
  }

  async function copyText(text, button, doneText) {
    try {
      await navigator.clipboard.writeText(text);
      flashButton(button, doneText);
    } catch {
      flashButton(button, "请手动复制");
    }
  }

  function cardCopySummary(item) {
    const parts = [item.id + " " + displayName(item)];
    if (item.type) parts.push("卡种：" + item.type);
    if (item.element) parts.push("属性：" + item.element);
    if (
      item.ap !== null &&
      item.ap !== undefined &&
      item.dp !== null &&
      item.dp !== undefined
    ) {
      parts.push("攻防：" + item.ap + " / " + item.dp);
    }
    const plainOrbs = (value) => String(value || "").replace(/\[(火|水|风|地|光|暗|无)(\d{1,2}|X)\]/g, "$1$2 ");
    if ((item.traits || []).length) parts.push("特征：" + item.traits.join("、"));
    if ((item.keywords || []).length) parts.push("关键词：" + item.keywords.map((k) => plainOrbs(k).trim()).join(" / "));
    (item.skills || []).forEach((sk) => {
      parts.push("[" + (sk.kind || "效果") + "] " + plainOrbs(sk.text || "").trim());
    });
    if (item.flavor) parts.push(item.flavor);
    return parts.join("\n");
  }

  function renderDetail(item) {
    const content = el("detail-content");
    content.replaceChildren();
    if (!item) {
      const placeholder = document.createElement("div");
      placeholder.className = "detail-placeholder";
      const title = document.createElement("strong");
      title.textContent = "选择任一张卡牌";
      const text = document.createElement("p");
      text.textContent =
        "详情会固定在这里。支持 / 搜索、← → 切卡、Esc 关闭，复制链接可直接定位到这张卡。";
      placeholder.append(title, text);
      content.append(placeholder);
      return;
    }

    const artWrap = document.createElement("div");
    artWrap.className = "detail-art-wrap";
    const nameText = displayName(item);
    if (item.image) {
      const image = document.createElement("img");
      image.className = "detail-art";
      image.src = item.image;
      image.alt = item.id + " " + nameText + " 卡面";
      image.decoding = "async";
      artWrap.append(image);
    } else {
      const empty = document.createElement("div");
      empty.className = "detail-art-empty";
      empty.textContent = "暂无卡图（已收录卡表文字信息）";
      artWrap.append(empty);
    }

    const originalLink = item.image ? document.createElement("a") : null;
    if (originalLink) {
      originalLink.className = "detail-original";
      originalLink.href = item.original_image || item.image;
      originalLink.target = "_blank";
      originalLink.rel = "noopener";
      originalLink.textContent = "新标签页打开完整原图，可放大核对 ↗";
    }

    const actions = document.createElement("div");
    actions.className = "detail-actions";
    const copyLinkBtn = document.createElement("button");
    copyLinkBtn.type = "button";
    copyLinkBtn.className = "detail-action-btn";
    copyLinkBtn.textContent = "复制分享链接";
    copyLinkBtn.addEventListener("click", () => {
      syncUrl();
      copyText(window.location.href, copyLinkBtn, "链接已复制");
    });
    const copyTextBtn = document.createElement("button");
    copyTextBtn.type = "button";
    copyTextBtn.className = "detail-action-btn";
    copyTextBtn.textContent = "复制卡号与文字";
    copyTextBtn.addEventListener("click", () => {
      copyText(cardCopySummary(item), copyTextBtn, "内容已复制");
    });
    actions.append(copyLinkBtn, copyTextBtn);

    const body = document.createElement("div");
    body.className = "detail-body";
    const id = document.createElement("p");
    id.className = "detail-id";
    id.textContent = item.id;
    const title = document.createElement("h2");
    title.className = "detail-title";
    title.id = "detail-title";
    title.textContent = nameText;
    const chips = document.createElement("div");
    chips.className = "detail-chips";
    [item.series, item.type, item.element].filter(Boolean).forEach((value, index) => {
      chips.append(createPill(value, index === 2 ? "element" : ""));
    });
    body.append(id, title, chips);
    if (detailPages.has(item.id)) {
      const pageLink = document.createElement("a");
      pageLink.href = "/cards/" + encodeURIComponent(item.id) + "/";
      pageLink.className = "detail-original card-permalink";
      pageLink.textContent = "查看独立图鉴页 →";
      body.append(pageLink);
    }

    const stats = [];
    if (item.cost && Object.keys(item.cost).length) {
      const orbs = Object.entries(item.cost)
        .map(([key, value]) => "[" + key + value + "]")
        .join("");
      const total = Object.values(item.cost).reduce((acc, v) => acc + Number(v || 0), 0);
      stats.push("门槛：" + orbs + "（合计 " + total + "）");
    } else if (item.type === "阵型") {
      stats.push("门槛：阵型无属性门槛");
    }
    if (
      item.ap !== null &&
      item.ap !== undefined &&
      item.dp !== null &&
      item.dp !== undefined
    ) {
      stats.push("攻防：" + item.ap + " / " + item.dp);
    }
    if (item.printed_stats) stats.push("卡面数值：" + item.printed_stats);
    if (stats.length) {
      const section = document.createElement("section");
      section.className = "detail-section";
      const heading = document.createElement("h3");
      heading.textContent = "属性与数值";
      const paragraph = document.createElement("p");
      appendRichText(paragraph, stats.join("\n"));
      section.append(heading, paragraph);
      body.append(section);
    }

    if (item.printed_id && item.printed_id !== item.id) {
      addSimpleSection(body, "卡面印刷编号", item.printed_id);
    }

    addTraitSection(body, item.traits || []);
    addKeywordSection(body, item.keywords || []);

    if ((item.skills || []).length) {
      addSkillSection(body, item.skills);
    } else if (item.data_status === "missing") {
      addSimpleSection(body, "卡牌说明", "纯插画卡面，无规则效果文字。");
    }

    if (item.flavor) addFlavorBlock(body, item.flavor);
    if (item.note) addSimpleSection(body, "版本备注", item.note);
    if (item.review) addSimpleSection(body, "核对备注", item.review, "review-note");
    if (item.deck_restriction) addSimpleSection(body, "构筑限制", item.deck_restriction);
    if (item.side_limit) addSimpleSection(body, "系列限制", String(item.side_limit));
    addRawOcrDetails(body, item.ocr_text, item.source);

    if (originalLink) {
      content.append(artWrap, originalLink, actions, body);
    } else {
      content.append(artWrap, actions, body);
    }
  }

  function render() {
    state.filtered = getFiltered();
    const pageCount = Math.max(1, Math.ceil(state.filtered.length / PAGE_SIZE));
    state.page = Math.min(Math.max(1, state.page), pageCount);
    const start = (state.page - 1) * PAGE_SIZE;
    const pageRows = state.filtered.slice(start, start + PAGE_SIZE);
    const grid = el("card-grid");
    grid.replaceChildren(...pageRows.map(makeCard));
    el("result-count").textContent =
      state.filtered.length.toLocaleString("zh-CN") + " 条结果";
    el("page-indicator").textContent = state.filtered.length
      ? "第 " + state.page + " / " + pageCount + " 页"
      : "";
    el("page-count").textContent = state.filtered.length
      ? start + 1 + "–" + (start + pageRows.length) + " / " + state.filtered.length
      : "";
    el("previous-page").disabled = state.page <= 1 || !state.filtered.length;
    el("next-page").disabled = state.page >= pageCount || !state.filtered.length;
    el("empty-state").hidden = state.filtered.length > 0;
  }

  function onFilterChange() {
    state.page = 1;
    render();
    syncUrl();
  }

  function stepSelected(delta) {
    if (!state.selected || !state.filtered.length) return;
    const index = state.filtered.findIndex((item) => item.id === state.selected.id);
    if (index < 0) return;
    const nextIndex = index + delta;
    if (nextIndex < 0 || nextIndex >= state.filtered.length) return;
    const nextPage = Math.floor(nextIndex / PAGE_SIZE) + 1;
    if (nextPage !== state.page) {
      state.page = nextPage;
      render();
    }
    selectCard(state.filtered[nextIndex]);
  }

  async function init() {
    const response = await fetch("./catalog.json");
    if (!response.ok) throw new Error("图鉴数据读取失败");
    state.catalog = (await response.json()).sort(compareId);
    state.catalog.forEach((item) => {
      item._search = buildSearchIndex(item);
    });

    fillSeriesSelect(el("series-filter"), state.catalog);
    fillSelect(
      el("type-filter"),
      Array.from(new Set(state.catalog.map((item) => item.type))),
      "全部卡种"
    );
    fillSelect(
      el("element-filter"),
      Array.from(
        new Set(
          state.catalog.flatMap((item) =>
            String(item.element || "").split(/\s+/).filter(Boolean)
          )
        )
      ),
      "全部属性"
    );
    fillSelect(
      el("trait-filter"),
      Array.from(new Set(state.catalog.flatMap((item) => item.traits || []))),
      "全部特征"
    );
    setCounts();

    const params = new URLSearchParams(window.location.search);
    if (params.get("q")) el("query").value = params.get("q");
    if (params.get("series")) el("series-filter").value = params.get("series");
    if (params.get("type")) el("type-filter").value = params.get("type");
    if (params.get("element")) el("element-filter").value = params.get("element");
    if (params.get("trait")) el("trait-filter").value = params.get("trait");
    if (params.get("status")) el("text-filter").value = params.get("status");
    if (params.get("sort")) el("sort-order").value = params.get("sort");

    render();

    const initialCardId = params.get("card");
    if (initialCardId) {
      const target = state.catalog.find((item) => item.id === initialCardId);
      selectCard(target || null, { skipUrl: true });
    } else {
      renderDetail(null);
    }

    el("card-grid").addEventListener("click", (event) => {
      const target = event.target instanceof Element ? event.target : null;
      const button = target && target.closest(".result-card button");
      if (!button) return;
      const card = button.closest(".result-card");
      const item = state.catalog.find((record) => record.id === card.dataset.cardId);
      selectCard(item);
    });
    [
      "query",
      "series-filter",
      "type-filter",
      "element-filter",
      "trait-filter",
      "text-filter",
      "sort-order",
    ].forEach((id) => {
      el(id).addEventListener(
        id === "query" ? "input" : "change",
        onFilterChange
      );
    });
    el("clear-filters").addEventListener("click", () => {
      el("query").value = "";
      el("series-filter").value = "";
      el("type-filter").value = "";
      el("element-filter").value = "";
      el("trait-filter").value = "";
      el("text-filter").value = "";
      el("sort-order").value = "id";
      state.page = 1;
      selectCard(null, { skipUrl: true });
      render();
      syncUrl();
      el("query").focus();
    });
    el("previous-page").addEventListener("click", () => {
      state.page -= 1;
      render();
    });
    el("next-page").addEventListener("click", () => {
      state.page += 1;
      render();
    });
    document.addEventListener("keydown", (event) => {
      const inField = ["INPUT", "TEXTAREA", "SELECT"].includes(
        document.activeElement.tagName
      );
      if (event.key === "/" && !inField) {
        event.preventDefault();
        el("query").focus();
      } else if (event.key === "ArrowRight" && !inField) {
        stepSelected(1);
      } else if (event.key === "ArrowLeft" && !inField) {
        stepSelected(-1);
      } else if (event.key === "Escape" && state.selected) {
        selectCard(null);
      }
    });
  }

  init().catch((error) => {
    el("record-count").textContent = "暂不可用";
    el("scope-note").textContent = "请稍后刷新页面";
    el("result-count").textContent = error.message;
    el("card-grid").replaceChildren();
    el("empty-state").hidden = false;
  });
})();
