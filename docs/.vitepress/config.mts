import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { defineConfig, type DefaultTheme } from 'vitepress'

// The address of the repository: it adds a GitHub link at the top and
// "Edit this page" at the bottom of each page.
const base = process.env.DOCS_BASE || '/'
const repository = 'https://github.com/xel-framework/xel'

// The name of a heading's link, the same as GitHub makes it: links with a # work in both.
const slugify = (text: string) =>
  text.trim().toLowerCase().replace(/[^\p{L}\p{N}\s_-]/gu, '').replace(/\s/g, '-')

const sidebar: DefaultTheme.SidebarItem[] = [
  {
    text: 'Getting started',
    items: [
      { text: 'Introduction', link: '/' },
      { text: 'Ready-to-play server', link: '/getting-started/ready-server' },
      { text: 'Installation', link: '/getting-started/installation' },
      { text: 'Backups and updates', link: '/getting-started/updating' },
      { text: 'Writing a script', link: '/getting-started/scripting' },
    ],
  },
  {
    text: 'xel_core',
    items: [
      { text: 'Overview', link: '/xel_core/overview' },
      {
        text: 'Configuration',
        collapsed: true,
        items: [
          { text: 'Main settings', link: '/xel_core/configuration/main' },
          { text: 'Staff groups', link: '/xel_core/configuration/groups' },
          { text: 'Jobs', link: '/xel_core/configuration/jobs' },
          { text: 'Gangs', link: '/xel_core/configuration/gangs' },
          { text: 'Items', link: '/xel_core/configuration/items' },
          { text: 'Weapons', link: '/xel_core/configuration/weapons' },
          { text: 'Guns and rounds', link: '/xel_core/configuration/guns' },
          { text: 'Looks', link: '/xel_core/configuration/looks' },
          { text: 'Vehicle names', link: '/xel_core/configuration/vehicles' },
          { text: 'People and animals', link: '/xel_core/configuration/peds' },
          { text: 'The game\'s food', link: '/xel_core/configuration/meals' },
          { text: 'Gestures', link: '/xel_core/configuration/anims' },
          { text: 'Languages', link: '/xel_core/configuration/languages' },
        ],
      },
      {
        text: 'Shared',
        collapsed: true,
        items: [
          { text: 'Functions', link: '/xel_core/shared/functions' },
          { text: 'Data', link: '/xel_core/shared/data' },
        ],
      },
      {
        text: 'Server',
        collapsed: true,
        items: [
          { text: 'Functions', link: '/xel_core/server/functions' },
          { text: 'Player object', link: '/xel_core/server/player' },
          { text: 'Events', link: '/xel_core/server/events' },
          { text: 'Commands', link: '/xel_core/commands' },
          { text: 'Reasons', link: '/xel_core/reasons' },
        ],
      },
      {
        text: 'Client',
        collapsed: true,
        items: [
          { text: 'Functions', link: '/xel_core/client/functions' },
          { text: 'Events', link: '/xel_core/client/events' },
        ],
      },
      { text: 'Interface', link: '/xel_core/interface' },
      { text: 'Places', link: '/xel_core/places' },
      { text: 'Zones', link: '/xel_core/zones' },
      { text: 'Interaction', link: '/xel_core/interaction' },
      { text: 'Job menu', link: '/xel_core/jobmenu' },
      { text: 'Inventory', link: '/xel_core/inventory' },
      { text: 'Blips', link: '/xel_core/blips' },
      { text: 'Animations', link: 'https://xel-anims.37-27-148-191.sslip.io/' },
      { text: 'Vehicles', link: '/xel_core/vehicles' },
      { text: 'Speedometer', link: '/xel_core/speedometer' },
      { text: 'Database', link: '/xel_core/database' },
    ],
  },
  {
    text: 'Add-on resources',
    items: [
      { text: 'xel_chat', link: '/addons/xel_chat' },
      { text: 'xel_banking', link: '/addons/xel_banking' },
      { text: 'xel_garage', link: '/addons/xel_garage' },
      { text: 'xel_keys', link: '/addons/xel_keys' },
      { text: 'xel_trunk', link: '/addons/xel_trunk' },
      { text: 'xel_wheel', link: '/addons/xel_wheel' },
      { text: 'xel_repair', link: '/addons/xel_repair' },
      { text: 'xel_mechanic', link: '/addons/xel_mechanic' },
      { text: 'xel_fuel', link: '/addons/xel_fuel' },
      { text: 'xel_shops', link: '/addons/xel_shops' },
      { text: 'xel_society', link: '/addons/xel_society' },
      { text: 'xel_jobs', link: '/addons/xel_jobs' },
      { text: 'xel_emotes', link: '/addons/xel_emotes' },
      { text: 'The gestures of xel_emotes', link: '/addons/xel_emotes-list' },
      { text: 'xel_clothing', link: '/addons/xel_clothing' },
      { text: 'xel_character', link: '/addons/xel_character' },
      { text: 'xel_tattoos', link: '/addons/xel_tattoos' },
      { text: 'xel_streetwear', link: '/addons/xel_streetwear' },
      { text: 'xel_id', link: '/addons/xel_id' },
      { text: 'xel_radio', link: '/addons/xel_radio' },
      { text: 'xel_report', link: '/addons/xel_report' },
      { text: 'xel_bug', link: '/addons/xel_bug' },
      { text: 'xel_fishing', link: '/addons/xel_fishing' },
      { text: 'xel_robbery', link: '/addons/xel_robbery' },
      { text: 'xel_grow', link: '/addons/xel_grow' },
      { text: 'xel_delivery', link: '/addons/xel_delivery' },
      { text: 'xel_farm', link: '/addons/xel_farm' },
      { text: 'xel_bills', link: '/addons/xel_bills' },
      { text: 'xel_jail', link: '/addons/xel_jail' },
      { text: 'xel_jobcenter', link: '/addons/xel_jobcenter' },
      { text: 'xel_school', link: '/addons/xel_school' },
      { text: 'xel_taxi', link: '/addons/xel_taxi' },
      { text: 'xel_rope', link: '/addons/xel_rope' },
      { text: 'xel_carry', link: '/addons/xel_carry' },
      { text: 'xel_ads', link: '/addons/xel_ads' },
      { text: 'xel_bag', link: '/addons/xel_bag' },
      { text: 'xel_dev', link: '/addons/xel_dev' },
      { text: 'xel_gunparts', link: '/addons/xel_gunparts' },
      { text: 'xel_housing', link: '/addons/xel_housing' },
      { text: 'xel_dice', link: '/addons/xel_dice' },
      { text: 'xel_phone', link: '/addons/xel_phone' },
      { text: 'xel_casino', link: '/addons/xel_casino' },
      { text: 'xel_loading', link: '/addons/xel_loading' },
      { text: 'xel_landmarks', link: '/addons/xel_landmarks' },
      { text: 'xel_decor', link: '/addons/xel_decor' },
      { text: 'xel_doors', link: '/addons/xel_doors' },
      { text: 'xel_template', link: '/addons/xel_template' },
    ],
  },
  {
    text: 'More',
    items: [
      { text: 'Platform limits', link: '/limits' },
      { text: 'Roadmap', link: '/roadmap' },
    ],
  },
  {
    text: 'Contributing',
    collapsed: true,
    items: [
      { text: 'Architecture', link: '/dev/architecture' },
      { text: 'Testing', link: '/dev/testing' },
      { text: 'Pictures of the character screen', link: '/dev/character-photos' },
      { text: 'Making a release', link: '/dev/release' },
      { text: 'Internal contracts', link: '/dev/contracts' },
      { text: 'Native bridge (plan)', link: '/dev/native-bridge' },
    ],
  },
]

// For AI assistants: llms.txt lists the pages, llms-full.txt is all of them in one file.
function forAssistants(out: string) {
  const site = 'https://xel-framework.github.io/xel'
  const docs = join(out, '../..')
  const pages: { text: string, link: string }[] = []
  const walk = (items: DefaultTheme.SidebarItem[]) => items.forEach((i) => {
    if (i.link?.startsWith('/')) pages.push({ text: i.text ?? '', link: i.link })
    if (i.items) walk(i.items)
  })
  walk(sidebar)
  const file = (link: string) => join(docs, link.endsWith('/') ? `${link}index.md` : `${link}.md`)
  const agents = readFileSync(join(docs, '../AGENTS.md'), 'utf8')
  writeFileSync(join(out, 'llms.txt'), [
    '# XEL', '', '> A roleplay framework for multiplayer servers, scripted in Luau.', '',
    `- [Everything in one file](${site}/llms-full.txt): start with its first part, the guide for coding agents`,
    ...pages.map(({ text, link }) => `- [${text}](${site}${link})`), '',
  ].join('\n'))
  writeFileSync(join(out, 'llms-full.txt'), [agents, ...pages.map(({ link }) => readFileSync(file(link), 'utf8'))].join('\n\n---\n\n'))
}

export default defineConfig({
  buildEnd: (site) => forAssistants(site.outDir),
  title: 'XEL',
  description: 'A roleplay framework for multiplayer servers',
  lang: 'en',
  base, // "/name-of-the-repository/" on GitHub Pages
  head: [
    ['link', { rel: 'icon', href: `${base}favicon.svg`, type: 'image/svg+xml' }],
    ['link', { rel: 'icon', href: `${base}favicon.ico`, sizes: '48x48' }],
    ['link', { rel: 'apple-touch-icon', href: `${base}apple-touch-icon.png` }],
    ['meta', { property: 'og:title', content: 'XEL' }],
    ['meta', { property: 'og:description', content: 'A roleplay framework for multiplayer servers' }],
    ['meta', { property: 'og:image', content: 'https://xel-framework.github.io/xel/social.png' }],
    ['meta', { name: 'twitter:card', content: 'summary_large_image' }],
  ],
  markdown: { anchor: { slugify } },
  themeConfig: {
    logo: { light: '/logo-light.svg', dark: '/logo-dark.svg', alt: 'XEL' },
    siteTitle: false, // the logo says it
    nav: [
      { text: 'Ready-to-play server', link: '/getting-started/ready-server' },
      { text: 'Installation', link: '/getting-started/installation' },
      { text: 'Functions', link: '/xel_core/server/functions' },
      { text: 'Commands', link: '/xel_core/commands' },
    ],
    sidebar,
    outline: { level: [2, 3], label: 'On this page' },
    search: { provider: 'local' },
    socialLinks: [
      ...(repository ? [{ icon: 'github', link: repository }] : []),
      { icon: 'discord', link: 'https://discord.gg/hDVnQeczrK' },
    ],
    editLink: repository ? { pattern: `${repository}/edit/main/docs/:path`, text: 'Edit this page' } : undefined,
  },
})
