import tailwindcss from '@tailwindcss/vite'

export default defineNuxtConfig({
  compatibilityDate: '2025-07-15',
  // SPA puro: sem cold start de servidor na Vercel distorcendo as medições,
  // e todas as chamadas saem direto do navegador (cenário real da anon_key exposta).
  ssr: false,
  devtools: { enabled: false },
  css: ['~/assets/css/main.css'],
  vite: { plugins: [tailwindcss()] },
  runtimeConfig: {
    public: {
      supabaseUrl: '', // preenchido por NUXT_PUBLIC_SUPABASE_URL
      supabaseAnonKey: '', // preenchido por NUXT_PUBLIC_SUPABASE_ANON_KEY
    },
  },
  app: {
    head: {
      title: 'Lab Engenharia Supabase + IA',
      htmlAttrs: { lang: 'pt-BR', class: 'dark' },
    },
  },
})
