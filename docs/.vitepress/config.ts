import { defineConfig } from 'vitepress'

export default defineConfig({
  title: 'updater.zig',
  description: 'Production-grade update checker and auto-updater for Zig applications',
  base: '/updater.zig/',

  head: [
    ['meta', { name: 'author', content: 'Muhammad Fiaz' }],
    ['meta', { name: 'keywords', content: 'zig, update checker, auto-updater, github, gitlab, codeberg' }],
    ['link', { rel: 'icon', type: 'image/svg+xml', href: '/logo.svg' }],
  ],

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
