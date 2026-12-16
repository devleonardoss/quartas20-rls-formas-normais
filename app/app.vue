<script setup lang="ts">
const { configurado, pronto, session, toast } = useSupabase()
</script>

<template>
  <div class="min-h-screen">
    <div v-if="!configurado" class="flex min-h-screen items-center justify-center p-6">
      <div class="card max-w-lg p-6">
        <h1 class="text-lg font-semibold">Falta configurar o Supabase</h1>
        <p class="mt-2 text-sm text-zinc-400">
          Copie <code>.env.example</code> para <code>.env</code> e preencha <code>NUXT_PUBLIC_SUPABASE_URL</code> e
          <code>NUXT_PUBLIC_SUPABASE_ANON_KEY</code> (na Vercel: Settings → Environment Variables). Depois reinicie o <code>npm run dev</code>.
        </p>
      </div>
    </div>

    <div v-else-if="!pronto" class="flex min-h-screen items-center justify-center">
      <span class="h-6 w-6 animate-spin rounded-full border-2 border-zinc-700 border-t-zinc-200" aria-label="Carregando" />
    </div>

    <LoginScreen v-else-if="!session" />

    <NuxtLayout v-else>
      <NuxtPage />
    </NuxtLayout>

    <Transition enter-from-class="opacity-0 translate-y-2" leave-to-class="opacity-0 translate-y-2" enter-active-class="transition" leave-active-class="transition">
      <div
        v-if="toast" role="status"
        class="fixed bottom-4 left-1/2 z-[60] flex max-w-md -translate-x-1/2 items-start gap-2 rounded-xl border bg-zinc-900 px-4 py-3 text-sm shadow-2xl"
        :class="toast.tipo === 'ok' ? 'border-emerald-500/30 text-emerald-100' : 'border-red-500/30 text-red-100'"
      >
        <Icone :nome="toast.tipo === 'ok' ? 'ok' : 'alerta'" :class="toast.tipo === 'ok' ? 'text-emerald-400' : 'text-red-400'" class="mt-0.5" />
        {{ toast.msg }}
      </div>
    </Transition>
  </div>
</template>
