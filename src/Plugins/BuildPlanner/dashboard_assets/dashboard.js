"use strict";

const $ = id => document.getElementById(id);
const token = document.querySelector('meta[name="pob-token"]').content;
const workspace = document.querySelector('meta[name="pob-workspace"]').content;
const storageKey = "pob-cn-build-comparison-v1" + (workspace ? ":" + workspace : "");
const maxBuilds = 5;
const money = value => Number(value.toFixed(3)).toLocaleString("zh-CN") + "D";
const estimateMoney = value => "约 " + Math.round(value).toLocaleString("zh-CN") + "D";

let state = {version: 1, builds: [], realm: "cn", league: ""};
let selected = 0;

function el(tag, contents = "", cls = "") {
  const node = document.createElement(tag);
  node.textContent = contents;
  if (cls) node.className = cls;
  return node;
}

function button(label, action, cls = "quiet") {
  const node = el("button", label, cls);
  node.type = "button";
  node.onclick = action;
  return node;
}

function status(message) {
  $("status").textContent = message;
}

function validBook(candidate) {
  return candidate?.version === 1 && Array.isArray(candidate.builds) && candidate.builds.length <= maxBuilds
    && candidate.builds.every(b => typeof b.report?.name === "string" && b.report.stats && Array.isArray(b.rows)
      && b.rows.every(r => typeof r.name === "string" && Number.isInteger(r.quantity)
        && r.quantity > 0 && (r.cost == null || (Number.isFinite(r.cost) && r.cost >= 0)))
      && b.notes && b.ratings);
}

function persist() {
  try {
    localStorage.setItem(storageKey, JSON.stringify(state));
  } catch {
    status("浏览器存储已满。请用“导出对比”保存这一组构筑。");
  }
}

async function api(route, data) {
  const response = await fetch("/api/" + route, {
    method: "POST",
    headers: {"Content-Type": "application/json", "X-PoB-Token": token},
    body: JSON.stringify(data)
  });
  const result = await response.json();
  if (!response.ok) throw new Error(result.error);
  return result;
}

const pages = [["ITEMS", "装备"], ["SKILLS", "技能"], ["TREE", "天赋"],
  ["CONFIG", "配置"], ["CALCS", "计算"], ["NOTES", "刷图与评分"]];
let selectedPage = "ITEMS";
let fullFrame = false;
const previewUrl = filename => /^pob-[a-z0-9-]+\.png$/.test(filename ?? "") ? "/previews/" + filename : null;

function totalPrice(build) {
  const hasEstimate = build.rows.some(row => Number.isFinite(row.estimate)) || Number.isFinite(build.reserve);
  const priced = build.rows.some(row => Number.isFinite(row.cost));
  const total = build.rows.reduce((sum, row) => sum + (row.cost ?? row.estimate ?? 0) * row.quantity, build.reserve ?? 0);
  return hasEstimate ? estimateMoney(total) : priced ? money(total) : "待核价";
}

function priceText(row) {
  const value = row.cost ?? row.estimate;
  if (!Number.isFinite(value)) return "待核价";
  return (row.cost == null ? "约 " : "") + money(value * row.quantity)
    + (row.quantity > 1 ? " / " + row.quantity + " 件" : "");
}

function priceTime(row) {
  const recorded = row.queriedAt || row.priceSource?.match(/20\d{2}[/-]\d{1,2}[/-]\d{1,2}(?:[ T]\d{1,2}:\d{2}(?::\d{2})?)?/)?.[0];
  if (recorded) return "检索于 " + recorded;
  if (row.cost === 0) return "已拥有";
  return "未记录检索时间";
}

function itemPriceFooter(row) {
  const footer = el("div", "", "item-price-footer");
  footer.append(el("strong", priceText(row), "gear-price"), el("small", priceTime(row), "gear-source"));
  return footer;
}

const tooltip = $("gear-tooltip");
let hovered = null;
let closeTimer;

function hideGearTooltip() {
  clearTimeout(closeTimer);
  hovered?.removeAttribute("aria-describedby");
  hovered = null;
  tooltip.hidden = true;
}

function positionTooltip(anchor) {
  const rect = anchor.getBoundingClientRect();
  const width = tooltip.offsetWidth;
  const height = tooltip.offsetHeight;
  const x = rect.right + 8 + width <= innerWidth - 8 ? rect.right + 8 : rect.left - width - 8;
  const fitsSide = x >= 8;
  const y = fitsSide ? rect.top : rect.bottom + 8 + height <= innerHeight - 8 ? rect.bottom + 8 : rect.top - height - 8;
  tooltip.style.left = Math.max(8, Math.min(x, innerWidth - width - 8)) + "px";
  tooltip.style.top = Math.max(8, Math.min(y, innerHeight - height - 8)) + "px";
}

function bindGearTooltip(anchor, row) {
  const path = previewUrl(row.tooltipImage);
  if (!path) return;
  const open = () => {
    clearTimeout(closeTimer);
    if (hovered === anchor && !tooltip.hidden) return;
    hovered?.removeAttribute("aria-describedby");
    hovered = anchor;
    anchor.setAttribute("aria-describedby", "gear-tooltip");
    const img = el("img", "", "native-tooltip-image");
    img.alt = row.name + " · PoB 装备词缀";
    img.onload = () => { if (hovered === anchor) positionTooltip(anchor); };
    img.onerror = () => { if (hovered === anchor) hideGearTooltip(); };
    img.src = path;
    const original = el("a", "", "native-tooltip-original");
    original.href = path;
    original.target = "_blank";
    original.rel = "noopener";
    original.title = "打开装备浮窗原图";
    original.append(img);
    tooltip.replaceChildren(original, itemPriceFooter(row));
    tooltip.hidden = false;
    positionTooltip(anchor);
  };
  const leave = () => { closeTimer = setTimeout(hideGearTooltip, 140); };
  anchor.addEventListener("pointerenter", open);
  anchor.addEventListener("pointerleave", leave);
  anchor.addEventListener("focus", open);
  anchor.addEventListener("blur", leave);
  anchor.addEventListener("click", open);
}

tooltip.addEventListener("pointerenter", () => clearTimeout(closeTimer));
tooltip.addEventListener("pointerleave", () => { closeTimer = setTimeout(hideGearTooltip, 140); });
document.addEventListener("pointerdown", event => {
  if (hovered && !hovered.contains(event.target) && !tooltip.contains(event.target)) hideGearTooltip();
});
document.addEventListener("keydown", event => { if (event.key === "Escape") hideGearTooltip(); });
window.addEventListener("resize", hideGearTooltip);
window.addEventListener("scroll", hideGearTooltip, {passive: true});

function renderCards() {
  const cards = $("cards");
  cards.replaceChildren();
  state.builds.forEach((build, i) => {
    const card = button("", () => {
      selected = i;
      state.selected = i;
      persist();
      render();
      $("cards").children[i]?.focus({preventScroll: true});
    }, "panel card");
    card.dataset.color = i;
    card.setAttribute("aria-pressed", String(i === selected));
    card.append(el("strong", build.report.name), el("small", "整套 " + totalPrice(build)));
    cards.append(card);
  });
}

function screenshotFrame(build, shot) {
  const path = previewUrl(shot.image);
  const region = shot.regions;
  const canvasWidth = region?.width || shot.width || 2560;
  const canvasHeight = region?.height || shot.height || 1369;
  const active = build.rows.filter(row => previewUrl(row.tooltipImage) && region?.slots?.[row.slot]);
  const crop = fullFrame ? null : shot.cropRegion;
  const width = crop?.width || canvasWidth;
  const height = crop?.height || canvasHeight;
  const left = crop?.x || 0;
  const top = crop?.y || 0;
  const scroll = el("div", "", "screenshot-scroll");
  const frame = el("div", "", "screenshot-frame");
  frame.style.aspectRatio = width + " / " + height;
  frame.style.minWidth = Math.min(width, 780) + "px";
  const img = el("img", "", "screenshot-image");
  img.alt = build.report.name + " · PoB " + shot.label;
  img.src = path;
  img.decoding = "async";
  img.style.width = canvasWidth / width * 100 + "%";
  img.style.left = -left / width * 100 + "%";
  img.style.top = -top / height * 100 + "%";
  img.onerror = () => { scroll.replaceChildren(el("p", "截图暂不可用。", "shot-unavailable")); };
  frame.append(img);
  for (const row of active) {
    const hit = region.slots[row.slot];
    if (hit.x < left || hit.y < top || hit.x + hit.width > left + width || hit.y + hit.height > top + height) continue;
    const hotspot = button("", null, "gear-hotspot");
    hotspot.setAttribute("aria-label", row.name);
    hotspot.style.left = (hit.x - left) / width * 100 + "%";
    hotspot.style.top = (hit.y - top) / height * 100 + "%";
    hotspot.style.width = hit.width / width * 100 + "%";
    hotspot.style.height = hit.height / height * 100 + "%";
    bindGearTooltip(hotspot, row);
    frame.append(hotspot);
  }
  scroll.append(frame);
  scroll.addEventListener("scroll", hideGearTooltip, {passive: true});
  return scroll;
}

function renderBudget(build) {
  const details = el("details", "", "budget-details");
  details.append(el("summary", "逐件造价 · " + totalPrice(build)));
  if (build.budgetPlan) details.append(el("p", build.budgetPlan, "muted"));
  const list = el("div", "", "price-list");
  for (const row of build.rows) {
    const native = previewUrl(row.tooltipImage);
    const entry = native ? button("", null, "price-entry") : el("div", "", "price-entry");
    entry.append(el("span", row.name), itemPriceFooter(row));
    if (native) bindGearTooltip(entry, row);
    list.append(entry);
  }
  details.append(list);
  return details;
}

function renderDetail() {
  hideGearTooltip();
  const detail = $("detail");
  detail.replaceChildren();
  const build = state.builds[selected];
  if (!build) return;
  const panel = el("section", "", "screenshot-panel");
  const available = new Map((build.previews ?? []).filter(shot => previewUrl(shot.image)).map(shot => [shot.page, shot]));
  if (available.size) {
    const bar = el("div", "", "screenshot-bar");
    const navigation = el("nav", "", "screenshot-tabs");
    navigation.setAttribute("aria-label", "PoB 截图页面");
    const page = available.has(selectedPage) ? selectedPage : [...available.keys()][0];
    for (const [key, label] of pages) {
      if (!available.has(key)) continue;
      const tab = button(label, () => {
        selectedPage = key;
        fullFrame = false;
        renderDetail();
        $("detail").querySelector('[aria-current="page"]')?.focus({preventScroll: true});
      });
      if (key === page) tab.setAttribute("aria-current", "page");
      navigation.append(tab);
    }
    const shot = available.get(page);
    bar.append(navigation);
    if (shot.cropRegion) {
      const toggle = button(fullFrame ? "看局部" : "看全页", () => { fullFrame = !fullFrame; renderDetail(); }, "quiet shot-control");
      bar.append(toggle);
    }
    const original = el("a", "打开原图", "shot-original");
    original.href = previewUrl(shot.image);
    original.target = "_blank";
    original.rel = "noopener";
    bar.append(original);
    panel.append(bar, screenshotFrame(build, shot));
  } else {
    panel.append(el("p", "这套构筑暂无 PoB 截图。", "shot-unavailable"));
  }
  panel.append(renderBudget(build));
  const remove = button("移出对比", () => {
    state.builds.splice(selected, 1);
    selected = Math.min(selected, Math.max(0, state.builds.length - 1));
    state.selected = selected;
    persist();
    render();
  }, "quiet remove-build");
  panel.append(remove);
  detail.append(panel);
}

function render() {
  const hasBuilds = state.builds.length > 0;
  $("empty").hidden = hasBuilds;
  $("workspace").hidden = !hasBuilds;
  $("export").disabled = !hasBuilds;
  renderCards();
  renderDetail();
}


$("import-form").onsubmit = async event => {
  event.preventDefault();
  if (state.builds.length >= maxBuilds) {
    status("一次可对比五套构筑。请先移除一套或导出当前对比。");
    return;
  }
  const name = $("build-name").value;
  const source = $("source").value;
  const target = $("target").value;
  $("import-button").disabled = true;
  status("正在导入并通过 PoB MCP 计算…");
  try {
    const result = await api("import", {name, source, target});
    state.builds.push({...result, notes: {}, ratings: {}});
    selected = state.builds.length - 1;
    $("source").value = "";
    $("build-name").value = "";
    persist();
    render();
    status("已加入对比。");
  } catch (error) {
    status(error.message);
  } finally {
    $("import-button").disabled = false;
  }
};

$("export").onclick = () => {
  const url = URL.createObjectURL(new Blob([JSON.stringify(state, null, 2)], {type: "application/json"}));
  const a = el("a");
  a.href = url;
  a.download = "PoB-CN-构筑对比.json";
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
};
$("restore-button").onclick = () => $("restore").click();
$("restore").onchange = async event => {
  const file = event.target.files[0];
  if (!file) return;
  try {
    if (file.size > 4 * 1024 * 1024) throw new Error("对比文件超过 4 MB。");
    const imported = JSON.parse(await file.text());
    if (!validBook(imported)) throw new Error("文件不是有效的 PoB CN 对比记录。");
    if (state.builds.length && !confirm("打开文件会替换当前对比。继续吗？")) return;
    state = imported;
    selected = 0;
    persist();
    render();
    status("已打开保存的对比。");
  } catch (error) {
    status(error.message);
  } finally {
    event.target.value = "";
  }
};

async function initialize() {
  try {
    const saved = JSON.parse(localStorage.getItem(storageKey));
    if (validBook(saved)) state = saved;
    else if (workspace && workspace !== "__DASHBOARD_WORKSPACE__") {
      const initial = await api("workspace", {});
      if (!validBook(initial)) throw new Error("无法打开此对比文件。");
      state = initial;
      persist();
    }
  } catch {
    status("无法读取之前保存的对比记录。");
  }
  if (Number.isInteger(state.selected) && state.selected >= 0 && state.selected < state.builds.length) {
    selected = state.selected;
  }
  if (state.builds.length) $("controls").open = false;
  render();
}
initialize();
