import {
  LOCALES,
  LOCALE_LABELS,
  PREVIEW_IMAGES,
  STORAGE_KEY,
  detectLocale,
  getCopy
} from "./i18n.js";
import {
  FALLBACK_RELEASE,
  GITHUB_ISSUES_URL,
  GITHUB_RELEASES_URL,
  GITHUB_REPO_URL,
  GITHUB_SECURITY_URL,
  LATEST_MANIFEST_PATH,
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

const CHEVRON_SVG = `<svg class="faq-chevron" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m6 9 6 6 6-6"/></svg>`;
const DOWNLOAD_ARROW_SVG = `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><path d="m7 10 5 5 5-5"/><path d="M12 15V3"/></svg>`;
const CHECK_SVG = `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 6 9 17l-5-5"/></svg>`;

const pageType = document.body.dataset.page || "home";
let currentLocale = readInitialLocale();
let currentRelease = { ...FALLBACK_RELEASE };
let downloadTriggered = false;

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
  setText("[data-i18n='nav-features']", copy.navFeatures);
  setText("[data-i18n='nav-faq']", copy.navFaq);
  setText("[data-i18n='nav-github']", copy.navGithub);
  setText("[data-i18n='footer-brand']", copy.brandFull);
  setText("[data-i18n='footer-tagline']", copy.footer.tagline);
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

  document.querySelectorAll("[data-external='repo']").forEach(a => a.setAttribute("href", GITHUB_REPO_URL));
  document.querySelectorAll("[data-external='releases']").forEach(a => a.setAttribute("href", GITHUB_RELEASES_URL));
  document.querySelectorAll("[data-external='issues']").forEach(a => a.setAttribute("href", GITHUB_ISSUES_URL));
  document.querySelectorAll("[data-external='security']").forEach(a => a.setAttribute("href", GITHUB_SECURITY_URL));

  syncInternalLinks(currentLocale);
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
          <span>v${channel.version}</span>
          ${DOWNLOAD_ARROW_SVG}
        </span>
      `;
      link.querySelector(".channel-title").textContent = getChannelTitle(copy, channel.id);
      link.querySelector(".channel-sub").textContent = getChannelSubtitle(copy, channel.id);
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
  if (pageType === "thanks") renderThanks(copy);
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

async function refreshLiveRelease() {
  try {
    const response = await fetch(LATEST_MANIFEST_PATH, {
      headers: { Accept: "application/json" },
      cache: "no-cache"
    });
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

render();
setupChannelMenu();
setupLanguageSwitcher();
refreshLiveRelease();
