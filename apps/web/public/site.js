import {
  CATEGORY_ORDER,
  countByCategory,
  filterMods,
  normalizeCatalog,
  pickLocalized,
  resolveCatalogUrl
} from "./catalog.js";
import {
  LOCALES,
  LOCALE_LABELS,
  PREVIEW_IMAGES,
  STORAGE_KEY,
  detectLocale,
  getCopy
} from "./i18n.js";
import {
  COMMUNITY_MODS_REPO_URL,
  FALLBACK_RELEASE,
  GITHUB_ISSUES_URL,
  GITHUB_MOD_SUBMISSION_URL,
  GITHUB_RELEASES_URL,
  GITHUB_REPO_URL,
  GITHUB_SECURITY_URL,
  LATEST_MANIFEST_PATH,
  MPM_CORE_REPO_URL,
  buildLocalizedPath,
  buildThanksUrl,
  findChannel,
  isValidVersion,
  normalizeReleaseManifest,
  resolveDownloadChannels
} from "./releases.js";

const FEATURE_ICONS = {
  catalog: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 8a2 2 0 0 0-1-1.73l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.73l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16Z"/><path d="m3.3 7 8.7 5 8.7-5"/><path d="M12 22V12"/></svg>`,
  switches: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="2" y="5" width="20" height="6" rx="3"/><circle cx="17" cy="8" r="1.5" fill="currentColor"/><rect x="2" y="13" width="20" height="6" rx="3"/><circle cx="7" cy="16" r="1.5" fill="currentColor"/></svg>`,
  shield: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10"/><path d="m9 12 2 2 4-4"/></svg>`,
  bolt: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M13 2 3 14h9l-1 8 10-12h-9l1-8Z"/></svg>`
};

const EXTERNAL_URLS = {
  repo: GITHUB_REPO_URL,
  releases: GITHUB_RELEASES_URL,
  issues: GITHUB_ISSUES_URL,
  security: GITHUB_SECURITY_URL,
  submission: GITHUB_MOD_SUBMISSION_URL,
  "mpm-core": MPM_CORE_REPO_URL,
  "community-mods": COMMUNITY_MODS_REPO_URL
};

const CHEVRON_SVG = `<svg class="faq-chevron" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m6 9 6 6 6-6"/></svg>`;
const DOWNLOAD_ARROW_SVG = `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><path d="m7 10 5 5 5-5"/><path d="M12 15V3"/></svg>`;
const CHECK_SVG = `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 6 9 17l-5-5"/></svg>`;

const RELEASE_TIMEOUT_MS = 8000;
const CATALOG_TIMEOUT_MS = 12000;

const pageType = document.body.dataset.page || "home";
let currentLocale = readInitialLocale();
let currentRelease = { ...FALLBACK_RELEASE };
let downloadTriggered = false;
let catalogAbortController = null;
let catalogRequestSeq = 0;

let catalogState = {
  status: "idle", // idle | loading | ready | error
  revision: "",
  mods: [],
  activeCategory: "all",
  query: "",
  activeModId: ""
};

function readStoredLocale() {
  try {
    return window.localStorage.getItem(STORAGE_KEY) || "";
  } catch {
    return "";
  }
}

function writeStoredLocale(locale) {
  try {
    window.localStorage.setItem(STORAGE_KEY, locale);
  } catch {
    // Ignore storage errors in private browsing modes.
  }
}

function readInitialLocale() {
  return detectLocale({
    search: window.location.search,
    stored: readStoredLocale(),
    languages: navigator.languages || [navigator.language]
  });
}

function setText(selector, text) {
  const el = document.querySelector(selector);
  if (el) el.textContent = text;
}

function setSegmentedText(selector, text) {
  const el = document.querySelector(selector);
  if (!el) return;
  el.replaceChildren();
  const parts = text.split(" · ");
  parts.forEach((part, index) => {
    if (index > 0) {
      const sep = document.createElement("span");
      sep.className = "meta-sep";
      sep.setAttribute("aria-hidden", "true");
      sep.textContent = "·";
      el.appendChild(sep);
    }
    const seg = document.createElement("span");
    seg.className = "meta-seg";
    seg.textContent = part;
    el.appendChild(seg);
  });
}

function setMetaDescription(content) {
  const meta = document.querySelector('meta[name="description"]');
  if (meta) meta.setAttribute("content", content);
}

function syncUrlLanguage(locale) {
  const url = new URL(window.location.href);
  url.searchParams.set("lang", locale);
  window.history.replaceState(null, "", `${url.pathname}${url.search}${url.hash}`);
}

function syncInternalLinks(locale) {
  document.querySelectorAll("[data-route]").forEach(link => {
    const route = link.getAttribute("data-route");
    if (!route) return;
    if (route.startsWith("#")) {
      link.setAttribute("href", pageType === "home" ? route : `${buildLocalizedPath("/", locale)}${route}`);
      return;
    }
    link.setAttribute("href", buildLocalizedPath(route, locale));
  });
}

function getChannelTitle(copy, channelId) {
  return channelId === "github" ? copy.home.channelGithubTitle : copy.home.channelMirrorTitle;
}

function getChannelSubtitle(copy, channelId) {
  return channelId === "github" ? copy.home.channelGithubSub : copy.home.channelMirrorSub;
}

function renderSharedChrome(copy) {
  document.documentElement.lang = copy.htmlLang;
  setText("[data-i18n='skip']", copy.skipToContent);
  setText("[data-i18n='brand-title']", copy.brandTitle);
  setText("[data-i18n='brand-sub']", copy.brandSub);
  setText("[data-i18n='nav-mods']", copy.navMods);
  setText("[data-i18n='nav-features']", copy.navFeatures);
  setText("[data-i18n='nav-ecosystem']", copy.navEcosystem);
  setText("[data-i18n='nav-faq']", copy.navFaq);
  setText("[data-i18n='nav-github']", copy.navGithub);
  setText("[data-i18n='footer-brand']", copy.brandFull);
  setText("[data-i18n='footer-tagline']", copy.footer.tagline);
  setText("[data-i18n='footer-mods']", copy.footer.mods);
  setText("[data-i18n='footer-sdk']", copy.footer.sdk);
  setText("[data-i18n='footer-community-mods']", copy.footer.communityMods);
  setText("[data-i18n='footer-privacy']", copy.footer.privacy);
  setText("[data-i18n='footer-releases']", copy.footer.releases);
  setText("[data-i18n='footer-issues']", copy.footer.issues);
  setText("[data-i18n='footer-github']", copy.footer.github);
  setText("[data-i18n='footer-notice']", copy.footer.notice);

  const langToggle = document.getElementById("language-toggle");
  const langCurrent = document.getElementById("language-current");
  const langMenu = document.getElementById("language-menu");
  if (langToggle) {
    langToggle.setAttribute("aria-label", copy.languageAria);
  }
  if (langCurrent) {
    langCurrent.textContent = LOCALE_LABELS[currentLocale] || LOCALE_LABELS["zh-CN"];
  }
  if (langMenu) {
    langMenu.replaceChildren();
    for (const locale of LOCALES) {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = "language-option";
      btn.setAttribute("role", "menuitemradio");
      btn.setAttribute("aria-checked", String(locale === currentLocale));
      btn.dataset.locale = locale;
      const label = document.createElement("span");
      label.textContent = LOCALE_LABELS[locale];
      btn.appendChild(label);
      if (locale === currentLocale) {
        btn.insertAdjacentHTML("beforeend", CHECK_SVG);
      }
      langMenu.appendChild(btn);
    }
  }

  document.querySelectorAll("[data-external]").forEach(a => {
    const key = a.getAttribute("data-external");
    if (key && EXTERNAL_URLS[key]) a.setAttribute("href", EXTERNAL_URLS[key]);
  });

  syncInternalLinks(currentLocale);
}

function updateCatalogTeaser(copy) {
  const home = copy.home;
  const teaserText = catalogState.status === "ready" && catalogState.mods.length
    ? home.catalogTeaserBadge.replace("{count}", String(catalogState.mods.length))
    : home.catalogTeaserBadgeFallback;
  setText("[data-i18n='catalog-teaser-badge']", teaserText);
}

function renderHome(copy) {
  const home = copy.home;
  const channels = resolveDownloadChannels(currentRelease, { currentOrigin: window.location.origin });
  const primaryChannel = channels[0];

  document.title = home.pageTitle;
  setMetaDescription(home.pageDescription);

  setSegmentedText("[data-i18n='eyebrow']", home.eyebrow);
  setText("[data-i18n='hero-line-1']", home.heroLine1);
  setText("[data-i18n='hero-line-2']", home.heroLine2);
  setText("[data-i18n='hero-subtitle']", home.heroSubtitle);
  setText("[data-i18n='download-label']", home.downloadWindows);
  setText("[data-i18n='download-version']", `v${primaryChannel.version}`);
  setSegmentedText("[data-i18n='support-note']", home.supportNote);
  setText("[data-i18n='preview-caption']", home.previewCaption);
  setText("[data-i18n='features-heading']", home.featuresHeading);
  setText("[data-i18n='features-lead']", home.featuresLead);

  updateCatalogTeaser(copy);
  setText("[data-i18n='catalog-teaser-desc']", home.catalogTeaserDesc);
  setText("[data-i18n='catalog-teaser-cta']", home.catalogTeaserCta);

  setText("[data-i18n='ecosystem-heading']", home.ecosystemHeading);
  setText("[data-i18n='ecosystem-lead']", home.ecosystemLead);
  setText("[data-i18n='faq-heading']", home.faqHeading);
  setText("[data-i18n='faq-lead']", home.faqLead);

  const primaryLink = document.getElementById("download-primary");
  if (primaryLink) {
    primaryLink.setAttribute(
      "href",
      buildThanksUrl({
        channel: primaryChannel.id,
        version: primaryChannel.version,
        locale: currentLocale,
        start: true
      })
    );
  }

  const toggleBtn = document.getElementById("channel-toggle");
  if (toggleBtn) {
    toggleBtn.setAttribute("aria-label", home.channelMenuAria);
  }

  const menu = document.getElementById("channel-menu");
  if (menu) {
    menu.replaceChildren();
    for (const channel of channels) {
      const link = document.createElement("a");
      link.className = "channel-option";
      link.setAttribute("role", "menuitem");
      link.href = buildThanksUrl({
        channel: channel.id,
        version: channel.version,
        locale: currentLocale,
        start: true
      });
      link.innerHTML = `
        <span class="channel-info">
          <span class="channel-title"></span>
          <span class="channel-sub"></span>
        </span>
        <span class="channel-meta">
          <span class="channel-version"></span>
          ${DOWNLOAD_ARROW_SVG}
        </span>
      `;
      link.querySelector(".channel-title").textContent = getChannelTitle(copy, channel.id);
      link.querySelector(".channel-sub").textContent = getChannelSubtitle(copy, channel.id);
      link.querySelector(".channel-version").textContent = `v${channel.version}`;
      menu.appendChild(link);
    }
  }

  const previewImg = document.getElementById("preview-image");
  if (previewImg) {
    const nextSrc = PREVIEW_IMAGES[currentLocale] || PREVIEW_IMAGES["zh-CN"];
    if (previewImg.getAttribute("src") !== nextSrc) {
      previewImg.setAttribute("src", nextSrc);
    }
    previewImg.setAttribute("alt", home.previewAlt);
  }

  const featureGrid = document.getElementById("feature-grid");
  if (featureGrid) {
    featureGrid.replaceChildren();
    for (const feature of home.features) {
      const card = document.createElement("article");
      card.className = "feature-card";
      card.innerHTML = `
        <div class="feature-icon tone-${feature.tone}">${FEATURE_ICONS[feature.icon] || ""}</div>
        <div class="feature-body">
          <h3></h3>
          <p></p>
        </div>
      `;
      card.querySelector("h3").textContent = feature.title;
      card.querySelector("p").textContent = feature.body;
      featureGrid.appendChild(card);
    }
  }

  const ecosystemGrid = document.getElementById("ecosystem-grid");
  if (ecosystemGrid) {
    ecosystemGrid.replaceChildren();
    for (const project of home.ecosystemProjects) {
      const card = document.createElement("article");
      card.className = "ecosystem-card";

      const top = document.createElement("div");
      top.className = "ecosystem-card-top";

      const badges = document.createElement("div");
      badges.className = "ecosystem-badges";
      for (const badge of project.badges) {
        const span = document.createElement("span");
        span.className = `pill-tag tone-${badge.tone}`;
        span.textContent = badge.text;
        badges.appendChild(span);
      }

      const repoSpan = document.createElement("span");
      repoSpan.className = "ecosystem-repo";
      repoSpan.textContent = project.repoLabel;
      top.append(badges, repoSpan);

      const h3 = document.createElement("h3");
      h3.textContent = project.title;

      const body = document.createElement("p");
      body.textContent = project.body;

      const link = document.createElement("a");
      link.className = "ecosystem-link";
      link.href = EXTERNAL_URLS[project.externalKey] || GITHUB_REPO_URL;
      link.target = "_blank";
      link.rel = "noopener noreferrer";
      const linkText = document.createElement("span");
      linkText.textContent = project.cta;
      const arrow = document.createElement("span");
      arrow.setAttribute("aria-hidden", "true");
      arrow.textContent = "↗";
      link.append(linkText, arrow);

      card.append(top, h3, body, link);
      ecosystemGrid.appendChild(card);
    }
  }

  const faqList = document.getElementById("faq-list");
  if (faqList) {
    const openIndex = [...faqList.querySelectorAll("details")].findIndex(item => item.open);
    faqList.replaceChildren();
    home.faqs.forEach((item, index) => {
      const details = document.createElement("details");
      details.className = "faq-item";
      details.name = "faq";
      if (index === openIndex) details.open = true;

      const summary = document.createElement("summary");
      const label = document.createElement("span");
      label.textContent = item.q;
      summary.appendChild(label);
      summary.insertAdjacentHTML("beforeend", CHEVRON_SVG);

      const answer = document.createElement("p");
      answer.className = "faq-answer";
      answer.textContent = item.a;

      details.append(summary, answer);
      faqList.appendChild(details);
    });
  }
}

function renderModDialog(copy) {
  const dialog = document.getElementById("mod-dialog");
  if (!dialog || !dialog.open || !catalogState.activeModId) return;
  const mod = catalogState.mods.find(item => item.id === catalogState.activeModId);
  if (!mod) {
    dialog.close();
    return;
  }
  const modsCopy = copy.mods;
  const channels = resolveDownloadChannels(currentRelease, { currentOrigin: window.location.origin });
  const primaryChannel = channels[0];

  const closeBtn = document.getElementById("mod-dialog-close");
  if (closeBtn) closeBtn.setAttribute("aria-label", modsCopy.modalCloseAria);

  const titleEl = document.getElementById("mod-dialog-title");
  if (titleEl) titleEl.textContent = pickLocalized(mod.name, currentLocale);

  const badgesEl = document.getElementById("mod-dialog-badges");
  if (badgesEl) {
    badgesEl.replaceChildren();
    const versionTag = document.createElement("span");
    versionTag.className = "pill-tag tone-ochre";
    versionTag.textContent = mod.version;
    badgesEl.appendChild(versionTag);

    const catTag = document.createElement("span");
    catTag.className = "pill-tag tone-steel";
    catTag.textContent = modsCopy.categories[mod.category] || mod.category;
    badgesEl.appendChild(catTag);

    if (mod.supportedGameVersions.length) {
      const gameTag = document.createElement("span");
      gameTag.className = "pill-tag tone-green";
      gameTag.textContent = `${modsCopy.gameVersionPrefix} ${mod.supportedGameVersions.join(" / ")}`;
      badgesEl.appendChild(gameTag);
    }
    if (mod.conflictGroup === "eight-player") {
      const conflictTag = document.createElement("span");
      conflictTag.className = "pill-tag tone-rust";
      conflictTag.textContent = modsCopy.conflictEightPlayer;
      badgesEl.appendChild(conflictTag);
    }
  }

  const mediaWrap = document.getElementById("mod-dialog-media");
  const coverImg = document.getElementById("mod-dialog-cover");
  if (mediaWrap && coverImg) {
    if (mod.coverUrl) {
      coverImg.onerror = () => {
        mediaWrap.hidden = true;
      };
      coverImg.src = mod.coverUrl;
      coverImg.alt = pickLocalized(mod.name, currentLocale);
      mediaWrap.hidden = false;
    } else {
      coverImg.onerror = null;
      coverImg.removeAttribute("src");
      coverImg.alt = "";
      mediaWrap.hidden = true;
    }
  }

  const summaryEl = document.getElementById("mod-dialog-summary");
  const summaryText = pickLocalized(mod.summary, currentLocale);
  if (summaryEl) {
    summaryEl.textContent = summaryText;
    summaryEl.hidden = !summaryText;
  }

  const detailEl = document.getElementById("mod-dialog-detail");
  const detailText = pickLocalized(mod.detail, currentLocale);
  if (detailEl) {
    detailEl.textContent = detailText;
    detailEl.hidden = !detailText;
  }
  setText("[data-i18n='modal-deps-heading']", modsCopy.modalDepsHeading);
  setText("[data-i18n='modal-notes-heading']", modsCopy.modalNotesHeading);
  setText("[data-i18n='modal-install-cta']", modsCopy.modalInstallCta);
  setText("[data-i18n='modal-repo-cta']", modsCopy.modalRepoCta);

  const depsWrap = document.getElementById("mod-dialog-deps-wrap");
  const depsList = document.getElementById("mod-dialog-deps");
  if (depsWrap && depsList) {
    depsList.replaceChildren();
    if (mod.requires.length) {
      depsWrap.hidden = false;
      for (const req of mod.requires) {
        const label = req.minVersion ? `${req.id} >= ${req.minVersion}` : req.id;
        if (req.id === "mpm-core") {
          const a = document.createElement("a");
          a.className = "mod-dep-link";
          a.href = MPM_CORE_REPO_URL;
          a.target = "_blank";
          a.rel = "noopener noreferrer";
          a.textContent = `${label} ↗`;
          depsList.appendChild(a);
        } else {
          const span = document.createElement("span");
          span.className = "mod-dep-link";
          span.textContent = label;
          depsList.appendChild(span);
        }
      }
    } else {
      depsWrap.hidden = true;
    }
  }

  const notesWrap = document.getElementById("mod-dialog-notes-wrap");
  const notesEl = document.getElementById("mod-dialog-notes");
  const notesText = mod.releaseNotes ? pickLocalized(mod.releaseNotes, currentLocale) : "";
  if (notesWrap && notesEl) {
    if (notesText) {
      notesEl.textContent = notesText;
      notesWrap.hidden = false;
    } else {
      notesWrap.hidden = true;
    }
  }

  const installLink = document.getElementById("mod-dialog-install");
  if (installLink) {
    installLink.href = buildThanksUrl({
      channel: primaryChannel.id,
      version: primaryChannel.version,
      locale: currentLocale,
      start: true
    });
  }

  const repoLink = document.getElementById("mod-dialog-repo");
  if (repoLink) {
    repoLink.href = mod.repoUrl;
  }
}

function openModDialog(modId) {
  const dialog = document.getElementById("mod-dialog");
  if (!dialog) return;
  catalogState.activeModId = modId;
  if (!dialog.open) dialog.showModal();
  renderModDialog(getCopy(currentLocale));
}

function syncCategorySelection() {
  const catBar = document.getElementById("mods-categories");
  if (!catBar) return;
  catBar.querySelectorAll("[data-category]").forEach(btn => {
    btn.setAttribute("aria-selected", String(btn.dataset.category === catalogState.activeCategory));
  });
}

function createCoverFallback(modId) {
  const fallback = document.createElement("div");
  fallback.className = "mod-cover-fallback";
  fallback.textContent = modId;
  return fallback;
}

function renderModsGrid(copy) {
  const modsCopy = copy.mods;
  const statusBox = document.getElementById("mods-status");
  const grid = document.getElementById("mods-grid");
  if (!grid || !statusBox) return;

  if (catalogState.status === "loading" || catalogState.status === "idle") {
    statusBox.hidden = true;
    grid.hidden = false;
    grid.replaceChildren();
    for (let i = 0; i < 6; i += 1) {
      const skel = document.createElement("div");
      skel.className = "mod-skeleton";
      skel.setAttribute("aria-hidden", "true");
      skel.innerHTML = `
        <div class="mod-skeleton-cover"></div>
        <div class="mod-skeleton-lines">
          <div class="mod-skeleton-line is-short"></div>
          <div class="mod-skeleton-line"></div>
          <div class="mod-skeleton-line"></div>
        </div>
      `;
      grid.appendChild(skel);
    }
    return;
  }

  if (catalogState.status === "error") {
    grid.hidden = true;
    grid.replaceChildren();
    statusBox.hidden = false;
    statusBox.replaceChildren();
    const h2 = document.createElement("h2");
    h2.textContent = modsCopy.errorTitle;
    const p = document.createElement("p");
    p.textContent = modsCopy.errorBody;
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = "btn-secondary";
    btn.textContent = modsCopy.retry;
    btn.addEventListener("click", () => loadLiveCatalog());
    statusBox.append(h2, p, btn);
    return;
  }

  const visible = filterMods(catalogState.mods, {
    category: catalogState.activeCategory,
    query: catalogState.query
  });

  if (!visible.length) {
    grid.hidden = true;
    grid.replaceChildren();
    statusBox.hidden = false;
    statusBox.replaceChildren();
    const h2 = document.createElement("h2");
    h2.textContent = modsCopy.emptyTitle;
    const p = document.createElement("p");
    p.textContent = modsCopy.emptyBody;
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = "btn-secondary";
    btn.textContent = modsCopy.resetFilters;
    btn.addEventListener("click", () => {
      catalogState.activeCategory = "all";
      catalogState.query = "";
      const searchInput = document.getElementById("mods-search-input");
      const searchClear = document.getElementById("mods-search-clear");
      if (searchInput) searchInput.value = "";
      if (searchClear) searchClear.hidden = true;
      syncCategorySelection();
      renderModsGrid(getCopy(currentLocale));
    });
    statusBox.append(h2, p, btn);
    return;
  }

  statusBox.hidden = true;
  grid.hidden = false;
  grid.replaceChildren();

  visible.forEach((mod, index) => {
    const modName = pickLocalized(mod.name, currentLocale);
    const modSummary = pickLocalized(mod.summary, currentLocale);
    const categoryLabel = modsCopy.categories[mod.category] || mod.category;

    const card = document.createElement("article");
    card.className = "mod-card";

    const coverBtn = document.createElement("button");
    coverBtn.type = "button";
    coverBtn.className = "mod-cover-btn";
    coverBtn.setAttribute("aria-label", `${modName} — ${modsCopy.detailsBtn}`);
    coverBtn.addEventListener("click", () => openModDialog(mod.id));

    if (mod.coverUrl) {
      const img = document.createElement("img");
      img.src = mod.coverUrl;
      img.alt = modName;
      img.loading = index >= 6 ? "lazy" : "eager";
      if (index < 3) img.fetchPriority = "high";
      img.decoding = "async";
      img.addEventListener("error", () => {
        img.replaceWith(createCoverFallback(mod.id));
      });
      coverBtn.appendChild(img);
    } else {
      coverBtn.appendChild(createCoverFallback(mod.id));
    }

    const badges = document.createElement("div");
    badges.className = "mod-cover-badges";
    if (mod.version) {
      const ver = document.createElement("span");
      ver.className = "mod-badge is-version";
      ver.textContent = mod.version;
      badges.appendChild(ver);
    }
    const cat = document.createElement("span");
    cat.className = "mod-badge";
    cat.textContent = categoryLabel;
    badges.appendChild(cat);
    coverBtn.appendChild(badges);

    const body = document.createElement("div");
    body.className = "mod-card-body";

    const titleH3 = document.createElement("h3");
    titleH3.className = "mod-card-title";
    const titleBtn = document.createElement("button");
    titleBtn.type = "button";
    titleBtn.textContent = modName;
    titleBtn.addEventListener("click", () => openModDialog(mod.id));
    titleH3.appendChild(titleBtn);

    const summaryP = document.createElement("p");
    summaryP.className = "mod-card-summary";
    summaryP.textContent = modSummary;

    const meta = document.createElement("div");
    meta.className = "mod-card-meta";
    if (mod.supportedGameVersions.length) {
      const gv = document.createElement("span");
      gv.className = "mod-chip";
      gv.textContent = `${modsCopy.gameVersionPrefix} ${mod.supportedGameVersions.join(" / ")}`;
      meta.appendChild(gv);
    }
    for (const req of mod.requires) {
      const dep = document.createElement("span");
      dep.className = "mod-chip is-dep";
      dep.textContent = `${modsCopy.requiresPrefix}: ${req.id}`;
      meta.appendChild(dep);
    }
    if (mod.conflictGroup === "eight-player") {
      const cg = document.createElement("span");
      cg.className = "mod-chip";
      cg.textContent = modsCopy.conflictEightPlayer;
      meta.appendChild(cg);
    }

    body.append(titleH3, summaryP, meta);

    const foot = document.createElement("div");
    foot.className = "mod-card-foot";

    const author = document.createElement("span");
    author.className = "mod-author";
    author.textContent = mod.isFirstParty ? modsCopy.firstPartyAuthor : mod.author || mod.repo;

    const actions = document.createElement("div");
    actions.className = "mod-card-actions";

    const detailBtn = document.createElement("button");
    detailBtn.type = "button";
    detailBtn.className = "mod-action-btn";
    detailBtn.textContent = modsCopy.detailsBtn;
    detailBtn.addEventListener("click", () => openModDialog(mod.id));

    const sourceLink = document.createElement("a");
    sourceLink.className = "mod-action-link";
    sourceLink.href = mod.repoUrl;
    sourceLink.target = "_blank";
    sourceLink.rel = "noopener noreferrer";
    sourceLink.textContent = `${modsCopy.sourceBtn} ↗`;

    actions.append(detailBtn, sourceLink);
    foot.append(author, actions);

    card.append(coverBtn, body, foot);
    grid.appendChild(card);
  });
}

function renderModsPage(copy) {
  const modsCopy = copy.mods;
  const channels = resolveDownloadChannels(currentRelease, { currentOrigin: window.location.origin });
  const primaryChannel = channels[0];

  document.title = modsCopy.pageTitle;
  setMetaDescription(modsCopy.pageDescription);

  setSegmentedText("[data-i18n='mods-eyebrow']", modsCopy.eyebrow);
  setText("[data-i18n='mods-heading']", modsCopy.heading);
  setText("[data-i18n='mods-subtitle']", modsCopy.subtitle);
  setText("[data-i18n='mods-download-cta']", modsCopy.downloadCta);
  setText("[data-i18n='mods-download-version']", `v${primaryChannel.version}`);
  setText("[data-i18n='mods-creator-note']", modsCopy.creatorNote);
  setText("[data-i18n='mods-creator-sdk']", modsCopy.creatorSdkLink);
  setText("[data-i18n='mods-creator-submit']", modsCopy.creatorSubmitLink);

  const downloadCta = document.getElementById("mods-download-cta");
  if (downloadCta) {
    downloadCta.href = buildThanksUrl({
      channel: primaryChannel.id,
      version: primaryChannel.version,
      locale: currentLocale,
      start: true
    });
  }

  const revEl = document.getElementById("mods-revision");
  if (revEl) {
    if (catalogState.revision) {
      revEl.textContent = `${modsCopy.revisionLabel} · ${catalogState.revision}`;
      revEl.hidden = false;
    } else {
      revEl.hidden = true;
    }
  }

  const searchInput = document.getElementById("mods-search-input");
  const searchClear = document.getElementById("mods-search-clear");
  if (searchInput) {
    searchInput.placeholder = modsCopy.searchPlaceholder;
    searchInput.setAttribute("aria-label", modsCopy.searchAria);
    if (searchInput.value !== catalogState.query) searchInput.value = catalogState.query;
  }
  if (searchClear) {
    searchClear.setAttribute("aria-label", modsCopy.searchClearAria);
    searchClear.hidden = !catalogState.query;
  }

  const catBar = document.getElementById("mods-categories");
  if (catBar) {
    const counts = countByCategory(catalogState.mods);
    if (catalogState.status === "ready" && catalogState.activeCategory !== "all" && !counts[catalogState.activeCategory]) {
      catalogState.activeCategory = "all";
    }
    catBar.replaceChildren();
    for (const catKey of ["all", ...CATEGORY_ORDER]) {
      if (catKey !== "all" && catalogState.status === "ready" && !counts[catKey]) continue;
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = "cat-tab";
      btn.setAttribute("role", "tab");
      btn.setAttribute("aria-selected", String(catalogState.activeCategory === catKey));
      btn.dataset.category = catKey;

      const label = document.createElement("span");
      label.textContent = modsCopy.categories[catKey] || catKey;
      btn.appendChild(label);

      if (catalogState.status === "ready") {
        const count = document.createElement("span");
        count.className = "cat-count";
        count.textContent = String(counts[catKey] ?? 0);
        btn.appendChild(count);
      }
      catBar.appendChild(btn);
    }
  }

  renderModsGrid(copy);
  renderModDialog(copy);
}

function triggerInstallerDownload(channel) {
  const anchor = document.createElement("a");
  anchor.href = channel.url;
  if (channel.sameOrigin) {
    anchor.download = channel.filename;
  }
  anchor.style.display = "none";
  document.body.appendChild(anchor);
  anchor.click();
  anchor.remove();
}

function renderThanks(copy) {
  const thanks = copy.thanks;
  const params = new URLSearchParams(window.location.search);
  const requestedChannel = params.get("channel") === "github" ? "github" : "mirror";
  const queryVersion = params.get("v");
  const effectiveRelease = isValidVersion(queryVersion)
    ? { version: queryVersion, mirrorPath: `/v1/app-downloads/${queryVersion}/setup.exe` }
    : currentRelease;

  const channels = resolveDownloadChannels(effectiveRelease, { currentOrigin: window.location.origin });
  const active = findChannel(channels, requestedChannel);
  const alternate = channels.find(item => item.id !== active.id) || channels[0];

  document.title = thanks.pageTitle;
  setMetaDescription(thanks.pageDescription);

  const summary = thanks.summaryTemplate
    .replace("{channel}", getChannelTitle(copy, active.id))
    .replace("{version}", `v${active.version}`);

  setText("[data-i18n='thanks-eyebrow']", thanks.eyebrow);
  setText("[data-i18n='thanks-heading']", thanks.heading);
  setText("[data-i18n='thanks-summary']", summary);
  setText("[data-i18n='thanks-retry']", `${thanks.retryDownload} (v${active.version})`);
  setText("[data-i18n='thanks-back']", thanks.backHome);
  setText("[data-i18n='thanks-file-label']", thanks.fileLabel);
  setText("[data-i18n='thanks-filename']", active.filename);
  setText("[data-i18n='thanks-switch-prefix']", thanks.switchChannelPrefix);
  setText("[data-i18n='thanks-switch-link']", getChannelTitle(copy, alternate.id));
  setText("[data-i18n='guide-badge']", thanks.guideBadge);
  setText("[data-i18n='guide-title']", thanks.guideTitle);
  setText("[data-i18n='guide-lead']", thanks.guideLead);
  setText("[data-i18n='guide-footnote']", thanks.guideFootnote);
  setText("[data-i18n='guide-releases']", thanks.viewReleases);

  const retryLink = document.getElementById("retry-download");
  if (retryLink) {
    retryLink.href = active.url;
    if (active.sameOrigin) retryLink.setAttribute("download", active.filename);
    else retryLink.removeAttribute("download");
  }

  const switchLink = document.getElementById("switch-channel");
  if (switchLink) {
    switchLink.href = buildThanksUrl({
      channel: alternate.id,
      version: active.version,
      locale: currentLocale,
      start: true
    });
  }

  const stepsList = document.getElementById("guide-steps");
  if (stepsList) {
    stepsList.replaceChildren();
    for (const step of thanks.steps) {
      const li = document.createElement("li");
      li.className = "guide-step";
      const h3 = document.createElement("h3");
      h3.textContent = step.title;
      const p = document.createElement("p");
      p.textContent = step.body;
      li.append(h3, p);
      stepsList.appendChild(li);
    }
  }

  if (!downloadTriggered && params.get("start") === "1") {
    downloadTriggered = true;
    const cleanUrl = new URL(window.location.href);
    cleanUrl.searchParams.delete("start");
    window.history.replaceState(null, "", `${cleanUrl.pathname}${cleanUrl.search}`);
    window.setTimeout(() => triggerInstallerDownload(active), 120);
  }
}

function renderPrivacy(copy) {
  const privacy = copy.privacy;
  document.title = privacy.pageTitle;
  setMetaDescription(privacy.pageDescription);

  setText("[data-i18n='privacy-back']", privacy.backHome);
  setText("[data-i18n='privacy-heading']", privacy.heading);
  setText("[data-i18n='privacy-meta']", privacy.meta);
  setText("[data-i18n='privacy-callout']", privacy.callout);
  setText("[data-i18n='privacy-link-repo']", privacy.linkRepo);
  setText("[data-i18n='privacy-link-security']", privacy.linkSecurity);
  setText("[data-i18n='privacy-link-issues']", privacy.linkIssues);

  const container = document.getElementById("privacy-sections");
  if (container) {
    container.replaceChildren();
    for (const section of privacy.sections) {
      const block = document.createElement("section");
      block.className = "privacy-section";
      const h2 = document.createElement("h2");
      h2.textContent = section.title;
      const p = document.createElement("p");
      p.textContent = section.body;
      block.append(h2, p);
      container.appendChild(block);
    }
  }
}

function render() {
  const copy = getCopy(currentLocale);
  renderSharedChrome(copy);
  if (pageType === "mods") renderModsPage(copy);
  else if (pageType === "thanks") renderThanks(copy);
  else if (pageType === "privacy") renderPrivacy(copy);
  else renderHome(copy);
}

function closeMenuById(toggleId, menuId) {
  const toggle = document.getElementById(toggleId);
  const menu = document.getElementById(menuId);
  if (toggle) toggle.setAttribute("aria-expanded", "false");
  if (menu) menu.hidden = true;
}

function setupChannelMenu() {
  const toggle = document.getElementById("channel-toggle");
  const menu = document.getElementById("channel-menu");
  if (!toggle || !menu) return;

  const closeMenu = () => closeMenuById("channel-toggle", "channel-menu");

  toggle.addEventListener("click", event => {
    event.stopPropagation();
    const nextOpen = toggle.getAttribute("aria-expanded") !== "true";
    if (nextOpen) closeMenuById("language-toggle", "language-menu");
    toggle.setAttribute("aria-expanded", String(nextOpen));
    menu.hidden = !nextOpen;
  });

  document.addEventListener("click", event => {
    if (!menu.hidden && !menu.contains(event.target) && !toggle.contains(event.target)) {
      closeMenu();
    }
  });

  document.addEventListener("keydown", event => {
    if (event.key === "Escape" && !menu.hidden) {
      closeMenu();
      toggle.focus();
    }
  });
}

function setupLanguageSwitcher() {
  const toggle = document.getElementById("language-toggle");
  const menu = document.getElementById("language-menu");
  if (!toggle || !menu) return;

  const closeMenu = () => closeMenuById("language-toggle", "language-menu");

  toggle.addEventListener("click", event => {
    event.stopPropagation();
    const nextOpen = toggle.getAttribute("aria-expanded") !== "true";
    if (nextOpen) closeMenuById("channel-toggle", "channel-menu");
    toggle.setAttribute("aria-expanded", String(nextOpen));
    menu.hidden = !nextOpen;
  });

  menu.addEventListener("click", event => {
    const option = event.target.closest("[data-locale]");
    if (!option) return;
    currentLocale = option.dataset.locale;
    writeStoredLocale(currentLocale);
    syncUrlLanguage(currentLocale);
    closeMenu();
    render();
  });

  document.addEventListener("click", event => {
    if (!menu.hidden && !menu.contains(event.target) && !toggle.contains(event.target)) {
      closeMenu();
    }
  });

  document.addEventListener("keydown", event => {
    if (event.key === "Escape" && !menu.hidden) {
      closeMenu();
      toggle.focus();
    }
  });
}

function setupModsControls() {
  if (pageType !== "mods") return;

  const catBar = document.getElementById("mods-categories");
  if (catBar) {
    catBar.addEventListener("click", event => {
      const tab = event.target.closest("[data-category]");
      if (!tab) return;
      catalogState.activeCategory = tab.dataset.category || "all";
      syncCategorySelection();
      renderModsGrid(getCopy(currentLocale));
    });
  }

  const searchInput = document.getElementById("mods-search-input");
  const searchClear = document.getElementById("mods-search-clear");
  if (searchInput) {
    searchInput.addEventListener("input", () => {
      catalogState.query = searchInput.value;
      if (searchClear) searchClear.hidden = !catalogState.query;
      renderModsGrid(getCopy(currentLocale));
    });
  }
  if (searchClear) {
    searchClear.addEventListener("click", () => {
      catalogState.query = "";
      if (searchInput) searchInput.value = "";
      searchClear.hidden = true;
      renderModsGrid(getCopy(currentLocale));
      if (searchInput) searchInput.focus();
    });
  }

  const dialog = document.getElementById("mod-dialog");
  const closeBtn = document.getElementById("mod-dialog-close");
  if (closeBtn && dialog) {
    closeBtn.addEventListener("click", () => dialog.close());
  }
  if (dialog) {
    dialog.addEventListener("click", event => {
      if (event.target === dialog) dialog.close();
    });
    dialog.addEventListener("close", () => {
      catalogState.activeModId = "";
    });
  }
}

async function fetchJsonWithTimeout(url, { timeoutMs, controller = new AbortController() } = {}) {
  const timer = window.setTimeout(() => controller.abort(), timeoutMs);
  try {
    const response = await fetch(url, {
      headers: { Accept: "application/json" },
      cache: "no-cache",
      signal: controller.signal
    });
    return response;
  } finally {
    window.clearTimeout(timer);
  }
}

async function refreshLiveRelease() {
  try {
    const response = await fetchJsonWithTimeout(LATEST_MANIFEST_PATH, { timeoutMs: RELEASE_TIMEOUT_MS });
    if (!response.ok || response.status === 204) return;
    const data = await response.json();
    const resolved = normalizeReleaseManifest(data);
    if (resolved.version !== currentRelease.version || resolved.mirrorPath !== currentRelease.mirrorPath) {
      currentRelease = resolved;
      render();
    }
  } catch {
    // Keep bundled fallback release cleanly when offline or during local preview.
  }
}

async function loadLiveCatalog() {
  if (pageType !== "mods" && pageType !== "home") return;
  if (catalogAbortController) catalogAbortController.abort();
  const controller = new AbortController();
  catalogAbortController = controller;
  const seq = ++catalogRequestSeq;

  if (pageType === "mods") {
    catalogState.status = "loading";
    renderModsGrid(getCopy(currentLocale));
  }
  try {
    const url = resolveCatalogUrl(window.location.origin);
    const response = await fetchJsonWithTimeout(url, { timeoutMs: CATALOG_TIMEOUT_MS, controller });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    const data = await response.json();
    if (seq !== catalogRequestSeq) return;
    const normalized = normalizeCatalog(data, { currentOrigin: window.location.origin });
    if (!normalized.mods.length) throw new Error("Empty catalog");
    catalogState = {
      ...catalogState,
      status: "ready",
      revision: normalized.revision,
      mods: normalized.mods
    };
    if (pageType === "home") updateCatalogTeaser(getCopy(currentLocale));
    else renderModsPage(getCopy(currentLocale));
  } catch {
    if (seq !== catalogRequestSeq) return;
    if (pageType === "mods") {
      catalogState.status = "error";
      renderModsGrid(getCopy(currentLocale));
    }
  } finally {
    if (catalogAbortController === controller) catalogAbortController = null;
  }
}

render();
setupChannelMenu();
setupLanguageSwitcher();
setupModsControls();
refreshLiveRelease();
loadLiveCatalog();
