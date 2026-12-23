import { defineConfig } from 'vitepress'
import llmstxt from 'vitepress-plugin-llms'

const SITE_URL = 'https://muhammad-fiaz.github.io/updater.zig'
const GA_ID = 'G-6BVYCRK57P'
const GTM_ID = 'GTM-P4M9T8ZR'
const ADSENSE_CLIENT_ID = 'ca-pub-2040560600290490'

export default defineConfig({
  title: 'updater.zig',
  description: 'Production-grade update checker and auto-updater for Zig applications',
  base: '/updater.zig/',
  lastUpdated: true,
  cleanUrls: false,

  sitemap: {
    hostname: `${SITE_URL}/`,
  },

  vite: {
    plugins: [llmstxt()],
  },

  head: [
    ['meta', { name: 'author', content: 'Muhammad Fiaz' }],
    ['meta', { name: 'keywords', content: 'zig, update checker, auto-updater, github, gitlab, codeberg' }],
    ['meta', { name: 'robots', content: 'index, follow' }],
    ['meta', { name: 'generator', content: 'VitePress' }],
    ['link', { rel: 'icon', type: 'image/svg+xml', href: '/updater.zig/logo.svg' }],

    // Google Analytics
    ['script', { async: '', src: `https://www.googletagmanager.com/gtag/js?id=${GA_ID}` }],
    ['script', {}, `window.dataLayer = window.dataLayer || [];
function gtag(){dataLayer.push(arguments);}
gtag('js', new Date());
gtag('config', '${GA_ID}');`],

    // Google Tag Manager
    ['script', {}, `(function(w,d,s,l,i){w[l]=w[l]||[];w[l].push({'gtm.start': new Date().getTime(),event:'gtm.js'});var f=d.getElementsByTagName(s)[0], j=d.createElement(s), dl=l!='dataLayer'?'&l='+l:''; j.async=true; j.src='https://www.googletagmanager.com/gtm.js?id='+i+dl; f.parentNode.insertBefore(j,f);})(window,document,'script','dataLayer','${GTM_ID}');`],

    // Google AdSense
    ['script', { async: '', src: `https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=${ADSENSE_CLIENT_ID}`, crossorigin: 'anonymous' }],

    // Microsoft Clarity
    ['script', {}, `(function(c,l,a,r,i,t,y){
      c[a]=c[a]||function(){(c[a].q=c[a].q||[]).push(arguments)};
      t=l.createElement(r);t.async=1;t.src="https://www.clarity.ms/tag/"+i;
      y=l.getElementsByTagName(r)[0];y.parentNode.insertBefore(t,y);
    })(window, document, "clarity", "script", "z5vdzih779");`],
  ],

  transformHtml(html) {
    const noscript = `<noscript><iframe src="https://www.googletagmanager.com/ns.html?id=${GTM_ID}" height="0" width="0" style="display:none;visibility:hidden"></iframe></noscript>`
    return html.replace(/<body([^>]*)>/, `<body$1>\n    ${noscript}`)
  },

  transformPageData(pageData) {
    const path = pageData.relativePath.replace(/\.md$/, '')
    let canonical: string
    if (path === 'index') canonical = `${SITE_URL}/`
    else if (path.endsWith('/index')) canonical = `${SITE_URL}/${path.slice(0, -'index'.length)}`
    else canonical = `${SITE_URL}/${path}.html`

    pageData.frontmatter.head ??= []
    pageData.frontmatter.head.push(
      ['link', { rel: 'canonical', href: canonical }],
      ['meta', { property: 'og:url', content: canonical }],
    )

    const breadcrumbParts = path.split('/').filter((part: string) => part && part !== 'index')
    if (breadcrumbParts.length > 0) {
      pageData.frontmatter.head.push([
        'script',
        { type: 'application/ld+json' },
        JSON.stringify({
          '@context': 'https://schema.org',
          '@type': 'BreadcrumbList',
          itemListElement: [
            { '@type': 'ListItem', position: 1, name: 'Home', item: `${SITE_URL}/` },
            {
              '@type': 'ListItem',
              position: 2,
              name: pageData.title || breadcrumbParts[breadcrumbParts.length - 1],
              item: canonical,
            },
          ],
        }),
      ])
    }
  },

  themeConfig: {
    logo: '/logo.svg',

    nav: [
      { text: 'Home', link: '/' },
      { text: 'Guide', link: '/guide/getting-started' },
      { text: 'API', link: '/api/' },
      { text: 'Providers', link: '/providers/' },
    ],

    sidebar: {
      '/guide/': [
        {
          text: 'Introduction',
          items: [
            { text: 'Getting Started', link: '/guide/getting-started' },
            { text: 'Installation', link: '/guide/installation' },
            { text: 'Quick Start', link: '/guide/quick-start' },
          ]
        },
        {
          text: 'Features',
          items: [
            { text: 'Build-time Checking', link: '/guide/build-time' },
            { text: 'Runtime Checking', link: '/guide/runtime' },
            { text: 'Version Comparison', link: '/guide/versioning' },
            { text: 'Custom Messages', link: '/guide/custom-messages' },
            { text: 'Auto-Update', link: '/guide/auto-update' },
          ]
        },
        {
          text: 'Advanced',
          items: [
            { text: 'Custom Providers', link: '/guide/custom-providers' },
            { text: 'Configuration', link: '/guide/configuration' },
            { text: 'Safety & Opt-out', link: '/guide/safety' },
          ]
        },
      ],
      '/api/': [
        {
          text: 'API Reference',
          items: [
            { text: 'Overview', link: '/api/' },
            { text: 'Core Types', link: '/api/core' },
            { text: 'Providers', link: '/api/providers' },
            { text: 'Version', link: '/api/version' },
            { text: 'Build Integration', link: '/api/build-integration' },
            { text: 'Runtime', link: '/api/runtime' },
          ]
        },
      ],
      '/providers/': [
        {
          text: 'Providers',
          items: [
            { text: 'Overview', link: '/providers/' },
            { text: 'GitHub', link: '/providers/github' },
            { text: 'GitLab', link: '/providers/gitlab' },
            { text: 'Codeberg', link: '/providers/codeberg' },
            { text: 'Self-hosted', link: '/providers/self-hosted' },
            { text: 'Custom', link: '/providers/custom' },
          ]
        },
      ],
    },

    socialLinks: [
      { icon: 'github', link: 'https://github.com/muhammad-fiaz/updater.zig' },
    ],

    footer: {
      message: 'Released under the MIT License.',
      copyright: 'Copyright (c) 2025 Muhammad Fiaz',
    },

    editLink: {
      pattern: 'https://github.com/muhammad-fiaz/updater.zig/edit/main/docs/:path',
      text: 'Edit this page on GitHub',
    },

    search: {
      provider: 'local',
    },
  },
})
