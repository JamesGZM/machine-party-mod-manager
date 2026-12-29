export const LOCALES = ["zh-CN", "zh-TW", "en"];
export const DEFAULT_LOCALE = "zh-CN";
export const STORAGE_KEY = "mpm-web-language";

export const LOCALE_LABELS = {
  "zh-CN": "简体中文",
  "zh-TW": "繁體中文",
  en: "English"
};

export const PREVIEW_IMAGES = {
  "zh-CN": "/assets/preview-zh-CN.webp",
  "zh-TW": "/assets/preview-zh-TW.webp",
  en: "/assets/preview-en.webp"
};

export function normalizeLocale(input) {
  if (typeof input !== "string") return null;
  const trimmed = input.trim();
  if (!trimmed) return null;
  if (/^en(-|$)/i.test(trimmed)) return "en";
  if (/^zh(-|$)/i.test(trimmed)) {
    return /Hant|TW|HK|MO/i.test(trimmed) ? "zh-TW" : "zh-CN";
  }
  return null;
}

export function detectLocale({ search = "", stored = "", languages = [] } = {}) {
  const params = new URLSearchParams(search);
  const fromQuery = normalizeLocale(params.get("lang"));
  if (fromQuery) return fromQuery;

  const fromStorage = normalizeLocale(stored);
  if (fromStorage) return fromStorage;

  if (Array.isArray(languages)) {
    for (const candidate of languages) {
      const matched = normalizeLocale(candidate);
      if (matched) return matched;
    }
  }
  return DEFAULT_LOCALE;
}

export const COPY = {
  "zh-CN": {
    htmlLang: "zh-CN",
    brandTitle: "MACHINE PARTY",
    brandSub: "模组管理器",
    brandFull: "Machine Party 模组管理器",
    skipToContent: "跳至正文",
    navMods: "已收录模组",
    navFeatures: "功能介绍",
    navEcosystem: "开放生态",
    navFaq: "常见问题",
    navGithub: "GitHub",
    languageAria: "选择界面语言",
    home: {
      pageTitle: "Machine Party 模组管理器 — 为《机械派对》打造的一键模组管理工具",
      pageDescription: "开源免费的《机械派对》桌面模组管理器：自动识别 Steam 目录，一键浏览、开关、安装与安全还原精选模组。",
      eyebrow: "开源免费 · Windows x64 · 适配 Steam《机械派对》",
      heroLine1: "为《机械派对》打造。",
      heroLine2: "装模组，本来就该这么简单。",
      heroSubtitle: "自动识别 Steam 游戏目录，一键安装、切换与安全还原精选模组。把时间留给开黑，而不是折腾文件。",
      downloadWindows: "下载 Windows 版",
      channelMenuAria: "选择下载渠道",
      channelMirrorTitle: "Cloudflare 镜像直连",
      channelMirrorSub: "推荐 · 国内直连高速下载",
      channelGithubTitle: "GitHub Releases",
      channelGithubSub: "开源仓库官方发布页",
      supportNote: "支持 Windows 10 / 11 (x64) · NSIS 安装包 · 内置签名自动更新",
      previewAlt: "Machine Party 模组管理器主界面：展示精选模组目录、版本号、单卡开关、状态筛选与批量操作",
      previewCaption: "从精选目录、单卡开关到批量操作与安全还原，一切尽在同一个窗口。",
      featuresHeading: "开黑之前，一切就绪。",
      featuresLead: "专为《机械派对》社区打造的桌面管理器，把繁琐的文件操作留在幕后。",
      catalogTeaserBadgeFallback: "精选验证模组目录",
      catalogTeaserBadge: "当前已收录 {count} 款验证模组",
      catalogTeaserDesc: "涵盖 8 人扩展、公开房间、多款原创小游戏与画质工具，实时同步线上目录。",
      catalogTeaserCta: "浏览已收录模组",
      ecosystemHeading: "开放生态与社区项目。",
      ecosystemLead: "以 MIT 开源核心库为共用底座，让模组作者与不同社区项目的小游戏实现双向兼容。",
      ecosystemProjects: [
        {
          id: "mpm-core",
          externalKey: "mpm-core",
          repoLabel: "JamesGZM/mpm-core",
          badges: [
            { text: "开发 SDK", tone: "ochre" },
            { text: "MIT", tone: "steel" }
          ],
          title: "mpm-core 模组开发 SDK",
          body: "面向《机械派对》模组作者与社区项目的共享运行库。提供 Hub v3 多小游戏共存、原生组队适配、对象池、事件总线、Hook 链与无头校验工具链。",
          cta: "查看 SDK 仓库"
        },
        {
          id: "game-mods",
          externalKey: "community-mods",
          repoLabel: "1140691970/MachineParty-Game-Mods",
          badges: [
            { text: "社区项目", tone: "green" },
            { text: "12 人联机", tone: "rust" },
            { text: "GPL-3.0", tone: "steel" }
          ],
          title: "MachineParty Game Mods · 12 人联机与小游戏套件",
          body: "社区独立开源的 12 人联机扩容、多难度内置人机与原创小游戏中心。底层同样基于 mpm-core 构建，自带独立桌面安装器并与本仓小游戏双向兼容。",
          cta: "访问社区仓库"
        }
      ],
      features: [
        {
          tone: "ochre",
          icon: "catalog",
          title: "精选模组目录",
          body: "收录 8 人扩展、公开房间与多款自研小游戏，支持三语搜索、分类筛选与自动前置依赖安装。"
        },
        {
          tone: "green",
          icon: "switches",
          title: "单卡开关与批量管理",
          body: "每个模组独立开关启用或禁用，支持批量安装、切换与卸载，几秒配好整场开黑环境。"
        },
        {
          tone: "rust",
          icon: "shield",
          title: "校验备份，安全还原",
          body: "写入前核对游戏进程、基线指纹与冲突规则，按副本保留独立备份并支持通过 Steam 干净还原。"
        },
        {
          tone: "steel",
          icon: "bolt",
          title: "镜像直连与签名更新",
          body: "目录同步与安装包优先走项目 Cloudflare 镜像源，不依赖 GitHub；客户端支持签名自动更新。"
        }
      ],
      faqHeading: "下载前，你可能想了解这些。",
      faqLead: "更多使用说明与模组投稿规范，可随时在 GitHub 仓库查看。",
      faqs: [
        {
          q: "软件完全免费和开源吗？",
          a: "是的。本项目采用 GPL-3.0 协议开源，全部代码、收录清单与发布流程均公开在 GitHub。永久免费，无广告，也不包含任何统计或遥测代码。"
        },
        {
          q: "支持哪些系统和游戏版本？",
          a: "当前提供 Windows 10 / 11 (x64) 安装包，启动后自动识别 Steam 中的《机械派对》（App ID 4108000），也支持在设置中手动选择游戏目录。游戏本体目前仅支持 Windows，macOS 管理器列入后续计划。"
        },
        {
          q: "下载慢，或浏览器 / Windows 弹出安全提示怎么办？",
          a: "点击下载按钮右侧箭头，即可在「Cloudflare 镜像直连」与「GitHub Releases」间切换。由于开源项目尚未购置商业代码签名证书，Edge 或 Windows SmartScreen 可能提示未知发布者；点击下载后跳转页附有「保留 / 仍要运行」指引，后续应用内更新均受签名校验保护。"
        },
        {
          q: "安装模组会损坏游戏原版文件吗？",
          a: "不会。管理器在修改任何文件前都会检查游戏是否已关闭、校验压缩包 SHA-256 与游戏文件指纹，并保留可恢复的独立备份；遇到未知改动或互斥冲突会主动停止，也可随时卸载或使用「还原 Steam 原版」恢复干净状态。"
        }
      ]
    },
    thanks: {
      pageTitle: "感谢下载 — Machine Party 模组管理器",
      pageDescription: "Machine Party 模组管理器 Windows 安装包下载与 SmartScreen 安装指引。",
      eyebrow: "感谢下载",
      heading: "安装包即将开始下载。",
      summaryTemplate: "正在通过 {channel} 获取 Windows x64 安装包（{version}）。如果没有自动弹出下载，可点击下方按钮手动开始。",
      retryDownload: "重新下载安装包",
      switchChannelPrefix: "下载慢？改用 ",
      backHome: "返回首页",
      fileLabel: "安装文件",
      guideBadge: "Windows 安装提示",
      guideTitle: "看到浏览器或 Windows 安全拦截？",
      guideLead: "独立开源安装包尚未购置昂贵的商业 EV 代码签名证书，下载或首次运行 setup.exe 时可能触发系统常规提醒，按以下两步即可放行：",
      steps: [
        {
          title: "1. Edge / 浏览器提示「不常见下载」",
          body: "将鼠标移至下载记录，点击右侧菜单（…）选择「保留」→ 展开「显示更多」→ 点击「仍然保留」。"
        },
        {
          title: "2. Windows SmartScreen 提示「已保护你的电脑」",
          body: "双击安装程序出现蓝色提示窗时，点击文字链接「更多信息」，再点击右下角「仍要运行」即可启动安装向导。"
        }
      ],
      guideFootnote: "你也可以随时前往 GitHub Releases 核对发行构建记录与全部开源代码。",
      viewReleases: "查看 GitHub Releases"
    },
    privacy: {
      pageTitle: "隐私说明 — Machine Party 模组管理器",
      pageDescription: "Machine Party 模组管理器与官方网站的隐私说明：零遥测、本地存储与透明网络请求。",
      backHome: "返回首页",
      heading: "隐私说明",
      meta: "Machine Party 模组管理器 · 开源协议：GPL-3.0-only · 零遥测、零广告",
      callout: "简而言之：本桌面管理器与本官网均不收集个人数据，不接入任何第三方统计、追踪或广告脚本。你的游戏目录、安装记录与文件备份全部只留在本地磁盘。",
      sections: [
        {
          title: "1. 我们不收集什么",
          body: "我们不收集账号信息、设备标识符、使用习惯、崩溃日志或访问统计。官方网站不植入 Google Analytics、Cloudflare Web Analytics 或其他第三方追踪脚本。"
        },
        {
          title: "2. 本地存储的数据",
          body: "桌面客户端仅在你的本机应用配置目录保存所选游戏路径（game-path.json）、各游戏副本的模组安装记录（installations.json）、下载缓存与原版文件备份。本官方网站仅在浏览器 localStorage 中保存你的语言选择（键名 mpm-web-language）。"
        },
        {
          title: "3. 必要的网络请求",
          body: "桌面客户端和官网只向项目自有 Cloudflare Worker 端点发起只读 HTTPS 请求，用于同步在线模组目录、下载已授权模组压缩包以及检查带签名校验的应用更新；你主动点击外部链接时才会访问 GitHub 或 Steam。"
        },
        {
          title: "4. 开源透明与安全联系",
          body: "所有源码与发布构建流程公开托管于 GitHub 仓库。如果你发现安全漏洞或隐私问题，请遵循仓库中的安全政策（SECURITY.md）私下报告；常规使用问题可通过 GitHub Issues 反馈。"
        }
      ],
      linkRepo: "GitHub 仓库",
      linkSecurity: "安全政策 (SECURITY.md)",
      linkIssues: "问题反馈 (Issues)"
    },
    mods: {
      pageTitle: "已收录模组 — Machine Party 模组管理器",
      pageDescription: "浏览 Machine Party 模组管理器当前已收录的全部社区与官方自研模组：支持三语搜索、分类筛选与实时版本同步。",
      eyebrow: "线上目录 · 实时同步",
      heading: "已收录模组",
      subtitle: "以下模组均已通过基线与适配审查；使用桌面管理器即可自动处理依赖、一键安装并安全还原。",
      downloadCta: "下载桌面管理器",
      revisionLabel: "目录版本",
      searchPlaceholder: "搜索模组名称或别名…",
      searchAria: "搜索已收录模组",
      searchClearAria: "清空搜索",
      categories: {
        all: "全部",
        expansion: "扩展",
        game: "游戏",
        tool: "工具",
        graphics: "画质"
      },
      loading: "正在同步线上模组目录…",
      errorTitle: "暂时无法读取线上目录",
      errorBody: "请检查网络连接后重试，或直接前往 GitHub 仓库查看最新模组列表。",
      retry: "重新加载",
      emptyTitle: "没有找到匹配的模组",
      emptyBody: "试试更换关键词，或切换回全部分类。",
      resetFilters: "重置筛选",
      firstPartyAuthor: "官方自研",
      gameVersionPrefix: "适配游戏",
      requiresPrefix: "前置依赖",
      conflictEightPlayer: "8 人模式互斥组",
      detailsBtn: "详情",
      sourceBtn: "源码",
      modalCloseAria: "关闭详情",
      modalNotesHeading: "当前版本更新说明",
      modalDepsHeading: "前置依赖",
      modalInstallCta: "下载管理器一键安装",
      modalRepoCta: "打开 GitHub 源码",
      creatorNote: "想为《机械派对》开发新模组或提交收录？",
      creatorSdkLink: "了解 mpm-core SDK",
      creatorSubmitLink: "提交模组投稿"
    },
    footer: {
      tagline: "为喜欢《机械派对》的玩家打造。",
      mods: "已收录模组",
      sdk: "mpm-core SDK",
      communityMods: "12 人联机套件",
      privacy: "隐私说明",
      releases: "更新日志",
      issues: "问题反馈",
      github: "GitHub",
      notice: "开源免费（GPL-3.0）· 社区自制项目，与游戏开发商无隶属关系。"
    }
  },

  "zh-TW": {
    htmlLang: "zh-TW",
    brandTitle: "MACHINE PARTY",
    brandSub: "模組管理器",
    brandFull: "Machine Party 模組管理器",
    skipToContent: "跳至主要內容",
    navMods: "已收錄模組",
    navFeatures: "功能介紹",
    navEcosystem: "開放生態",
    navFaq: "常見問題",
    navGithub: "GitHub",
    languageAria: "選擇介面語言",
    home: {
      pageTitle: "Machine Party 模組管理器 — 為《機械派對》打造的一鍵模組管理工具",
      pageDescription: "開源免費的《機械派對》桌面模組管理器：自動辨識 Steam 目錄，一鍵瀏覽、開關、安裝與安全還原精選模組。",
      eyebrow: "開源免費 · Windows x64 · 支援 Steam《機械派對》",
      heroLine1: "為《機械派對》打造。",
      heroLine2: "裝模組，本來就該這麼簡單。",
      heroSubtitle: "自動辨識 Steam 遊戲目錄，一鍵安裝、切換與安全還原精選模組。把時間留給同樂，而不是折騰檔案。",
      downloadWindows: "下載 Windows 版",
      channelMenuAria: "選擇下載渠道",
      channelMirrorTitle: "Cloudflare 鏡像直連",
      channelMirrorSub: "推薦 · 全球邊緣高速下載",
      channelGithubTitle: "GitHub Releases",
      channelGithubSub: "開源儲存庫官方發布頁",
      supportNote: "支援 Windows 10 / 11 (x64) · NSIS 安裝程式 · 內建簽章自動更新",
      previewAlt: "Machine Party 模組管理器主畫面：顯示精選模組目錄、版本號、單卡開關、狀態篩選與批量操作",
      previewCaption: "從精選目錄、單卡開關到批量操作與安全還原，一切盡在同一個視窗。",
      featuresHeading: "開玩之前，一切就緒。",
      featuresLead: "專為《機械派對》社群打造的桌面管理工具，把繁瑣的檔案操作留在幕後。",
      catalogTeaserBadgeFallback: "精選驗證模組目錄",
      catalogTeaserBadge: "目前已收錄 {count} 款驗證模組",
      catalogTeaserDesc: "涵蓋 8 人擴展、公開房間、多款原創小遊戲與畫質工具，即時同步線上目錄。",
      catalogTeaserCta: "瀏覽已收錄模組",
      ecosystemHeading: "開放生態與社群專案。",
      ecosystemLead: "以 MIT 開源核心庫為共用底座，讓模組作者與不同社群專案的小遊戲實現雙向相容。",
      ecosystemProjects: [
        {
          id: "mpm-core",
          externalKey: "mpm-core",
          repoLabel: "JamesGZM/mpm-core",
          badges: [
            { text: "開發 SDK", tone: "ochre" },
            { text: "MIT", tone: "steel" }
          ],
          title: "mpm-core 模組開發 SDK",
          body: "面向《機械派對》模組作者與社群專案的共享運行庫。提供 Hub v3 多小遊戲共存、原生組隊適配、物件池、事件匯流排、Hook 鏈與無頭校驗工具鏈。",
          cta: "查看 SDK 儲存庫"
        },
        {
          id: "game-mods",
          externalKey: "community-mods",
          repoLabel: "1140691970/MachineParty-Game-Mods",
          badges: [
            { text: "社群專案", tone: "green" },
            { text: "12 人連線", tone: "rust" },
            { text: "GPL-3.0", tone: "steel" }
          ],
          title: "MachineParty Game Mods · 12 人連線與小遊戲套件",
          body: "社群獨立開源的 12 人連線擴容、多難度內建人機與原創小遊戲中心。底層同樣基於 mpm-core 建構，自帶獨立桌面安裝器並與本倉小遊戲雙向相容。",
          cta: "造訪社群儲存庫"
        }
      ],
      features: [
        {
          tone: "ochre",
          icon: "catalog",
          title: "精選模組目錄",
          body: "收錄 8 人擴展、公開房間與多款自研小遊戲，支援三語搜尋、分類篩選與自動安裝前置依賴。"
        },
        {
          tone: "green",
          icon: "switches",
          title: "單卡開關與批量管理",
          body: "每個模組皆可獨立開關啟用或停用，支援批量安裝、切換與解除安裝，幾秒就配好同樂環境。"
        },
        {
          tone: "rust",
          icon: "shield",
          title: "校驗備份，安全還原",
          body: "寫入前核對遊戲程序、基線指紋與衝突規則，依副本保留獨立備份並支援透過 Steam 乾淨還原。"
        },
        {
          tone: "steel",
          icon: "bolt",
          title: "鏡像直連與簽章更新",
          body: "目錄同步與安裝包優先透過專案 Cloudflare 鏡像來源，不依賴 GitHub；客戶端支援簽章自動更新。"
        }
      ],
      faqHeading: "下載前，你可能想了解這些。",
      faqLead: "更多使用說明與模組投稿規範，可隨時前往 GitHub 儲存庫查看。",
      faqs: [
        {
          q: "軟體完全免費且開源嗎？",
          a: "是的。本專案採 GPL-3.0 授權開源，所有程式碼、收錄清單與發布流程皆公開於 GitHub。永久免費、無廣告，也不含任何遙測或追蹤程式碼。"
        },
        {
          q: "支援哪些系統與遊戲版本？",
          a: "目前提供 Windows 10 / 11 (x64) 安裝程式，啟動後會自動尋找 Steam 中的《機械派對》（App ID 4108000），也可於設定手動選擇遊戲目錄。遊戲本體目前僅支援 Windows，macOS 管理器列入後續計畫。"
        },
        {
          q: "下載較慢，或瀏覽器 / Windows 跳出安全警告怎麼辦？",
          a: "點選下載按鈕右側箭頭即可在「Cloudflare 鏡像直連」與「GitHub Releases」間切換。因開源專案尚未購置商業程式碼簽章憑證，Edge 或 Windows SmartScreen 可能提示未知發行者；下載後頁面附有「保留 / 仍要執行」步驟，後續應用內更新皆受簽章驗證保護。"
        },
        {
          q: "安裝模組會損壞遊戲原版檔案嗎？",
          a: "不會。管理器在改動任何檔案前都會確認遊戲已關閉、驗證壓縮包 SHA-256 與遊戲檔案指紋，並保留可恢復的獨立備份；遇到未知改動或互斥衝突會主動停止，也能隨時解除安裝或使用「還原 Steam 原版」恢復乾淨狀態。"
        }
      ]
    },
    thanks: {
      pageTitle: "感謝下載 — Machine Party 模組管理器",
      pageDescription: "Machine Party 模組管理器 Windows 安裝程式下載與 SmartScreen 安裝指引。",
      eyebrow: "感謝下載",
      heading: "安裝程式即將開始下載。",
      summaryTemplate: "正在透過 {channel} 取得 Windows x64 安裝檔（{version}）。若沒有自動開始下載，請點擊下方按鈕手動重試。",
      retryDownload: "重新下載安裝程式",
      switchChannelPrefix: "下載較慢？改用 ",
      backHome: "返回首頁",
      fileLabel: "安裝檔案",
      guideBadge: "Windows 安裝提示",
      guideTitle: "看到瀏覽器或 Windows 安全攔截？",
      guideLead: "獨立開源安裝檔尚未購置商業 EV 程式碼簽章憑證，下載或首次執行 setup.exe 時可能觸發系統常規提醒，依下列兩步即可放行：",
      steps: [
        {
          title: "1. Edge / 瀏覽器提示「不常見下載」",
          body: "將滑鼠移至下載項目，點擊右側選單（…）選擇「保留」→ 展開「顯示更多」→ 點擊「仍然保留」。"
        },
        {
          title: "2. Windows SmartScreen 提示「已保護您的電腦」",
          body: "執行安裝程式出現藍色提示視窗時，點擊文字連結「其他資訊」，再點擊右下角「仍要執行」即可啟動安裝精靈。"
        }
      ],
      guideFootnote: "你也可以隨時前往 GitHub Releases 核對建置紀錄與完整開源程式碼。",
      viewReleases: "查看 GitHub Releases"
    },
    privacy: {
      pageTitle: "隱私說明 — Machine Party 模組管理器",
      pageDescription: "Machine Party 模組管理器與官方網站的隱私說明：零遙測、本機儲存與透明網路請求。",
      backHome: "返回首頁",
      heading: "隱私說明",
      meta: "Machine Party 模組管理器 · 開源授權：GPL-3.0-only · 零遙測、零廣告",
      callout: "簡而言之：本桌面管理器與本官網均不收集個人資料，不植入任何第三方分析、追蹤或廣告腳本。你的遊戲目錄、安裝紀錄與檔案備份全都只留在你的本機磁碟。",
      sections: [
        {
          title: "1. 我們不收集什麼",
          body: "我們不收集帳號資訊、裝置識別碼、使用行為、當機紀錄或流量統計。官方網站不載入 Google Analytics、Cloudflare Web Analytics 或其他第三方追蹤腳本。"
        },
        {
          title: "2. 本機儲存的資料",
          body: "桌面客戶端僅在你的本機設定目錄保存遊戲路徑偏好（game-path.json）、各遊戲副本的模組安裝紀錄（installations.json）、下載快取與原版檔案備份。本官方網站僅在瀏覽器 localStorage 保存你的介面語言選擇（鍵名 mpm-web-language）。"
        },
        {
          title: "3. 必要的網路請求",
          body: "桌面客戶端與官網只向專案自有 Cloudflare Worker 端點發起唯讀 HTTPS 請求，用於同步線上模組目錄、下載已授權模組套件及檢查具簽章驗證的應用更新；僅在你主動點擊外部連結時才會前往 GitHub 或 Steam。"
        },
        {
          title: "4. 開源透明與安全回報",
          body: "所有原始碼與發布建置流程公開託管於 GitHub 儲存庫。若發現安全漏洞或隱私疑慮，請依儲存庫中的安全政策（SECURITY.md）私下回報；一般使用問題歡迎透過 GitHub Issues 提出。"
        }
      ],
      linkRepo: "GitHub 儲存庫",
      linkSecurity: "安全政策 (SECURITY.md)",
      linkIssues: "問題回報 (Issues)"
    },
    mods: {
      pageTitle: "已收錄模組 — Machine Party 模組管理器",
      pageDescription: "瀏覽 Machine Party 模組管理器目前已收錄的全部社群與官方自研模組：支援三語搜尋、分類篩選與即時版本同步。",
      eyebrow: "線上目錄 · 即時同步",
      heading: "已收錄模組",
      subtitle: "以下模組皆已通過基線與適配審查；使用桌面管理器即可自動處理依賴、一鍵安裝並安全還原。",
      downloadCta: "下載桌面管理器",
      revisionLabel: "目錄版本",
      searchPlaceholder: "搜尋模組名稱或別名…",
      searchAria: "搜尋已收錄模組",
      searchClearAria: "清空搜尋",
      categories: {
        all: "全部",
        expansion: "擴展",
        game: "遊戲",
        tool: "工具",
        graphics: "畫質"
      },
      loading: "正在同步線上模組目錄…",
      errorTitle: "暫時無法讀取線上目錄",
      errorBody: "請檢查網路連線後重試，或直接前往 GitHub 儲存庫查看最新模組清單。",
      retry: "重新載入",
      emptyTitle: "找不到符合條件的模組",
      emptyBody: "試著更換關鍵字，或切換回全部分類。",
      resetFilters: "重設篩選",
      firstPartyAuthor: "官方自研",
      gameVersionPrefix: "支援遊戲",
      requiresPrefix: "前置依賴",
      conflictEightPlayer: "8 人模式互斥群組",
      detailsBtn: "詳情",
      sourceBtn: "原始碼",
      modalCloseAria: "關閉詳情",
      modalNotesHeading: "目前版本更新說明",
      modalDepsHeading: "前置依賴",
      modalInstallCta: "下載管理器一鍵安裝",
      modalRepoCta: "開啟 GitHub 原始碼",
      creatorNote: "想為《機械派對》開發新模組或提交收錄？",
      creatorSdkLink: "了解 mpm-core SDK",
      creatorSubmitLink: "提交模組投稿"
    },
    footer: {
      tagline: "為喜歡《機械派對》的玩家打造。",
      mods: "已收錄模組",
      sdk: "mpm-core SDK",
      communityMods: "12 人連線套件",
      privacy: "隱私說明",
      releases: "更新紀錄",
      issues: "問題回報",
      github: "GitHub",
      notice: "開源免費（GPL-3.0）· 社群自製專案，與遊戲開發商無隸屬關係。"
    }
  },

  en: {
    htmlLang: "en",
    brandTitle: "MACHINE PARTY",
    brandSub: "Mod Manager",
    brandFull: "Machine Party Mod Manager",
    skipToContent: "Skip to content",
    navMods: "Mods",
    navFeatures: "Features",
    navEcosystem: "Ecosystem",
    navFaq: "FAQ",
    navGithub: "GitHub",
    languageAria: "Choose language",
    home: {
      pageTitle: "Machine Party Mod Manager — One-click mod management for Machine Party",
      pageDescription: "Free, open-source desktop mod manager for Machine Party: auto-detects Steam copies, browses curated mods, and installs or restores cleanly.",
      eyebrow: "Free & Open Source · Windows x64 · Steam Machine Party",
      heroLine1: "Made for Machine Party.",
      heroLine2: "One-click mods, zero hassle.",
      heroSubtitle: "Auto-detects your Steam copy to browse, toggle, install, and cleanly restore curated mods from one desktop window.",
      downloadWindows: "Download for Windows",
      channelMenuAria: "Choose download mirror",
      channelMirrorTitle: "Cloudflare Mirror",
      channelMirrorSub: "Recommended · Direct edge CDN",
      channelGithubTitle: "GitHub Releases",
      channelGithubSub: "Official open-source repository",
      supportNote: "Windows 10 / 11 (x64) · NSIS installer · Signed in-app updates",
      previewAlt: "Machine Party Mod Manager window showing curated mods, version badges, enable/disable toggles, filters, and batch mode",
      previewCaption: "From curated discovery and per-mod toggles to batch actions and clean recovery—all in one window.",
      featuresHeading: "Ready before the party starts.",
      featuresLead: "A focused desktop tool built for Machine Party players, keeping file safety behind the scenes.",
      catalogTeaserBadgeFallback: "Curated & verified mod catalog",
      catalogTeaserBadge: "{count} curated & verified mods",
      catalogTeaserDesc: "Includes 8-player expansions, public lobbies, original minigames, and utility tools synced live from our catalog.",
      catalogTeaserCta: "Browse curated mods",
      ecosystemHeading: "Open ecosystem & community projects.",
      ecosystemLead: "Built around a shared MIT runtime so mod authors and community suites stay mutually compatible.",
      ecosystemProjects: [
        {
          id: "mpm-core",
          externalKey: "mpm-core",
          repoLabel: "JamesGZM/mpm-core",
          badges: [
            { text: "Mod SDK", tone: "ochre" },
            { text: "MIT", tone: "steel" }
          ],
          title: "mpm-core Mod Development SDK",
          body: "Shared core runtime library for Machine Party mod creators and partner tools. Ships Minigame Hub v3, native team support, object pooling, event bus, hook chains, and headless validation tooling.",
          cta: "Explore SDK repo"
        },
        {
          id: "game-mods",
          externalKey: "community-mods",
          repoLabel: "1140691970/MachineParty-Game-Mods",
          badges: [
            { text: "Community", tone: "green" },
            { text: "12-Player", tone: "rust" },
            { text: "GPL-3.0", tone: "steel" }
          ],
          title: "MachineParty Game Mods · 12-Player & Minigames Suite",
          body: "Independent open-source 12-player multiplayer expansion, multi-difficulty lobby bots, and original minigames hub. Built on mpm-core with its own desktop installer and two-way minigame compatibility.",
          cta: "Visit community repo"
        }
      ],
      features: [
        {
          tone: "ochre",
          icon: "catalog",
          title: "Curated mod catalog",
          body: "Includes 8-player expansions, public lobbies, and original minigames with trilingual search, filters, and automatic dependencies."
        },
        {
          tone: "green",
          icon: "switches",
          title: "Per-mod switches & batch mode",
          body: "Toggle individual mods on or off and install, switch, or uninstall multiple mods together before starting a lobby."
        },
        {
          tone: "rust",
          icon: "shield",
          title: "Verified backups & restore",
          body: "Checks running processes, game fingerprints, and conflicts before editing files, with per-copy backups and Steam restore."
        },
        {
          tone: "steel",
          icon: "bolt",
          title: "Fast mirror & signed updates",
          body: "Syncs the online catalog and approved packages via our Cloudflare Worker without needing GitHub; app updates are cryptographically signed."
        }
      ],
      faqHeading: "A few things before you download.",
      faqLead: "Full guides, changelogs, and mod submission docs live in our GitHub repository.",
      faqs: [
        {
          q: "Is it completely free and open source?",
          a: "Yes. Machine Party Mod Manager is licensed under GPL-3.0-only with all source code, catalog metadata, and release workflows public on GitHub. Free forever, with no ads and no telemetry."
        },
        {
          q: "Which platforms and game versions are supported?",
          a: "Windows 10 / 11 (x64) is supported today. The app automatically finds your Steam installation of Machine Party (App ID 4108000), or lets you pick a folder manually. Machine Party itself is Windows-only; macOS manager support is planned for later."
        },
        {
          q: "Slow download, or seeing a browser / SmartScreen warning?",
          a: "Click the arrow next to the Download button to switch between our Cloudflare Mirror and GitHub Releases. Because this community build does not purchase a commercial EV code-signing certificate, Edge or Windows SmartScreen may show a standard warning—our post-download page walks through keeping and running it, and in-app updates verify cryptographic signatures."
        },
        {
          q: "Will installing mods break my original game files?",
          a: "No. Before changing any file, the manager verifies the game is closed, checks package SHA-256 digests and baseline game fingerprints, and saves restorable backups per copy. Unknown modifications stop writes safely, and you can uninstall or run Steam Restore anytime."
        }
      ]
    },
    thanks: {
      pageTitle: "Thanks for downloading — Machine Party Mod Manager",
      pageDescription: "Download Machine Party Mod Manager for Windows and follow the SmartScreen walkthrough if prompted.",
      eyebrow: "Thanks for downloading",
      heading: "Your download is starting.",
      summaryTemplate: "Fetching the Windows x64 installer ({version}) via {channel}. If the download did not start automatically, use the button below.",
      retryDownload: "Download again",
      switchChannelPrefix: "Slow download? Try ",
      backHome: "Back to home",
      fileLabel: "Installer file",
      guideBadge: "Windows Install Note",
      guideTitle: "Seeing a browser or Windows security warning?",
      guideLead: "Open-source Windows installers without a paid commercial EV certificate can trigger routine warnings on first download. Two quick clicks let it through:",
      steps: [
        {
          title: "1. Edge / browser says “isn’t commonly downloaded”",
          body: "Hover the download entry, open the menu (…), choose “Keep”, expand “Show more”, and select “Keep anyway”."
        },
        {
          title: "2. Windows SmartScreen says “Windows protected your PC”",
          body: "When running setup.exe, click “More info” on the blue prompt, then click “Run anyway” to start the installer."
        }
      ],
      guideFootnote: "Want to inspect the release first? Source code and CI build logs are public on GitHub Releases.",
      viewReleases: "View GitHub Releases"
    },
    privacy: {
      pageTitle: "Privacy Policy — Machine Party Mod Manager",
      pageDescription: "Privacy policy for Machine Party Mod Manager and its official website: zero telemetry, local-only data, and read-only update endpoints.",
      backHome: "Back to home",
      heading: "Privacy Policy",
      meta: "Machine Party Mod Manager · License: GPL-3.0-only · Zero telemetry",
      callout: "In short: neither the desktop manager nor this website collects personal data, analytics, or advertising identifiers. Your game paths, install records, and backups stay strictly on your own disk.",
      sections: [
        {
          title: "1. What we do not collect",
          body: "We do not collect accounts, hardware IDs, usage metrics, crash reports, or pageview analytics. This website loads no Google Analytics, Cloudflare Web Analytics, or third-party tracking scripts."
        },
        {
          title: "2. Data stored locally",
          body: "The desktop app stores your chosen game path (game-path.json), per-copy mod records (installations.json), package caches, and vanilla backups exclusively in your local configuration directory. This website stores only your chosen interface language in browser localStorage (key: mpm-web-language)."
        },
        {
          title: "3. Required network requests",
          body: "The desktop client and website only make read-only HTTPS requests to the project’s Cloudflare Worker endpoints to fetch the mod catalog, approved packages, and signed app update metadata. External requests to GitHub or Steam occur only when you open those links."
        },
        {
          title: "4. Open-source transparency & security contact",
          body: "All source code and release workflows are publicly auditable on GitHub. To report a security or privacy issue privately, follow SECURITY.md in the repository; general questions and bug reports are welcome on GitHub Issues."
        }
      ],
      linkRepo: "GitHub repository",
      linkSecurity: "Security policy (SECURITY.md)",
      linkIssues: "GitHub Issues"
    },
    mods: {
      pageTitle: "Curated Mods — Machine Party Mod Manager",
      pageDescription: "Browse all curated community and first-party mods supported by Machine Party Mod Manager, synced live with trilingual search and category filters.",
      eyebrow: "Live Catalog · Auto-Synced",
      heading: "Curated Mods",
      subtitle: "Every mod below is checked against game baselines and adapter rules. Use the desktop manager for one-click install, dependency setup, and clean restore.",
      downloadCta: "Download Manager",
      revisionLabel: "Catalog",
      searchPlaceholder: "Search mods or aliases…",
      searchAria: "Search curated mods",
      searchClearAria: "Clear search",
      categories: {
        all: "All",
        expansion: "Expansion",
        game: "Game",
        tool: "Tool",
        graphics: "Graphics"
      },
      loading: "Syncing live mod catalog…",
      errorTitle: "Could not load the live catalog",
      errorBody: "Check your connection and retry, or view the latest list on GitHub.",
      retry: "Retry",
      emptyTitle: "No matching mods found",
      emptyBody: "Try another search term or switch back to All categories.",
      resetFilters: "Reset filters",
      firstPartyAuthor: "First-party",
      gameVersionPrefix: "Game",
      requiresPrefix: "Requires",
      conflictEightPlayer: "8-player exclusive group",
      detailsBtn: "Details",
      sourceBtn: "Source",
      modalCloseAria: "Close details",
      modalNotesHeading: "Latest release notes",
      modalDepsHeading: "Dependencies",
      modalInstallCta: "Download manager to install",
      modalRepoCta: "Open GitHub source",
      creatorNote: "Want to build a new mod for Machine Party or submit one to the catalog?",
      creatorSdkLink: "Explore mpm-core SDK",
      creatorSubmitLink: "Submit a mod"
    },
    footer: {
      tagline: "Made for players who love Machine Party.",
      mods: "Curated mods",
      sdk: "mpm-core SDK",
      communityMods: "12-Player Suite",
      privacy: "Privacy policy",
      releases: "Release notes",
      issues: "Issues",
      github: "GitHub",
      notice: "Free & open source (GPL-3.0) · Community project, not affiliated with the game’s developer."
    }
  }
};

export function getCopy(locale) {
  return COPY[normalizeLocale(locale) || DEFAULT_LOCALE];
}
