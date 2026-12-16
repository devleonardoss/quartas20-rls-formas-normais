# 🧪 Lab Engenharia Supabase + IA

**Formas Normais, Índices e RLS na prática.** Os mesmos 100 mil pedidos em duas modelagens:

- 🔴 **Jeito Vibe-Code:** um tabelão gerado "no automático" pela IA. Repete tudo, não tem índices e deixa a segurança aberta.
- 🟢 **Jeito Profissional:** tabelas normalizadas, índices nos lugares certos e RLS blindado.

Toda a lógica de performance, integridade e segurança mora **no PostgreSQL**. O front em Nuxt só mostra o resultado. Por isso tudo o que você aprender aqui vale para React, Next, Flutter ou qualquer outro framework.

> 📘 **Aluno?** Depois de rodar o projeto, siga o [Guia do Aluno](./docs/GUIA_DO_ALUNO.md): roteiro de estudo, exercícios e perguntas.

---

## 🚀 Rodando em 5 minutos

### 1. Crie um projeto gratuito no Supabase
Entre em [supabase.com](https://supabase.com), clique em **New project** e espere o banco ficar pronto (leva cerca de 1 minuto).

### 2. Desative a confirmação de e-mail
Vá em **Authentication → Providers → Email** e **desligue "Confirm email"**.
Sem isso, o login em 1 clique cria a conta mas não entra: o Supabase fica esperando você clicar num e-mail que nunca chega.

### 3. Rode os 4 scripts SQL, na ordem
Abra o **SQL Editor**, cole e execute cada arquivo de [`/supabase`](./supabase), um por vez:

| Ordem | Arquivo | O que faz |
|---|---|---|
| 1 | `01_cenario_vibe_code.sql` | Tabelão `pedidos_vibe`, faturamento sem RLS e perfil vulnerável |
| 2 | `02_cenario_profissional.sql` | Tabelas normalizadas, índices, RLS, proteção de coluna e trigger de perfil |
| 3 | `03_seed_100k.sql` | 100 mil pedidos espelhados nos dois cenários (cerca de 10 s) |
| 4 | `04_rpcs_didaticas.sql` | Funções de medição (`EXPLAIN ANALYZE`) e `resetar_lab()` |

Os scripts podem ser executados de novo quando quiser. Se rodar o `01` outra vez, rode também o `02`, o `03` e o `04` em seguida.

### 4. Configure as variáveis de ambiente
Pegue os valores em **Project Settings → API**:

```bash
cp .env.example .env
# edite o .env com NUXT_PUBLIC_SUPABASE_URL e NUXT_PUBLIC_SUPABASE_ANON_KEY
npm install
npm run dev
```

**Para publicar na Vercel:** importe o repositório e cadastre as mesmas duas variáveis em **Settings → Environment Variables**. Não precisa configurar mais nada. O app roda como SPA (`ssr: false`), então não há servidor nem cold start atrapalhando as medições.

> A `anon_key` é pública de propósito: ela vai parar no navegador de qualquer visitante. Quem protege os dados é o **RLS**, nunca o segredo da chave. Esse é o ponto central do lab.

---

## 🧭 Como o sistema funciona

O app é o **Lojista.app**, um painel de e-commerce de verdade, com login, menu lateral e as telas Visão geral, Pedidos, Clientes, Produtos, Financeiro e Minha conta.

- **Seletor "Banco"** (no topo): troca o banco usado pelo sistema inteiro entre 🔴 **Vibe-Code** e 🟢 **Profissional**. São as mesmas telas e os mesmos 100 mil pedidos, com o comportamento do banco escolhido.
- **Painel "Laboratório"** (à direita): mostra os **desafios da tela aberta**, com os números dos dois bancos lado a lado, e o **log de todas as chamadas** ao banco, com o SQL/cURL equivalente.

| Tela | O que se aprende |
|---|---|
| **Visão geral** | 1FN: "Mouse Gamer vendidos" conta pedidos no tabelão e soma unidades no normalizado. B-Tree: "Pedidos pagos recentes" mostra o tempo real do Postgres (Seq Scan × Index Scan). Peso em disco. |
| **Pedidos** | 3FN, anomalia de exclusão: apagar o único pedido da Maria apaga a cliente no tabelão. RLS: pedir os pedidos da outra loja. |
| **Clientes** | 3FN, anomalia de atualização: trocar o e-mail do João reescreve ~5.000 linhas × 1. GIN `pg_trgm` na busca `ILIKE '%termo%'`. |
| **Produtos** | 2FN, anomalia de inserção: no tabelão não dá para cadastrar produto sem venda. |
| **Minha conta / Financeiro** | Escalonamento de privilégio: virar `admin` pelo navegador com um `PATCH`, e ver o painel financeiro "trancado" só por um `v-if`. |

**Entre como TechStore Alpha (Loja A)** para os desafios do João e da Maria, que são clientes dessa loja.

O botão **Resetar** (rodapé do menu lateral) desfaz todas as alterações dos desafios.

### Duas observações honestas sobre os números
- **Disco:** sem os índices, o modelo normalizado ocupa um pouco menos que o tabelão. Com os índices, ocupa mais. Índice custa espaço em disco. A vitória da normalização é a **integridade dos dados**, não o tamanho.
- **Busca "Silva":** com `LIMIT 20` e um termo muito comum, o tabelão acha 20 resultados logo nas primeiras páginas e pode até ganhar. Pesquise **"Exclusão"**, um termo raro, para ver o tabelão ler as 100 mil linhas.

---

## 🕵️ Roteiro do ataque: F12 → Network → Copy as fetch → Console

Faça esta demonstração ao vivo no Chrome ou no Edge:

1. Entre como **TechStore Alpha**, selecione o banco 🔴 **Vibe-Code** no topo e abra **Minha conta**.
2. Aperte **F12** e vá para a aba **Network**. Se quiser, filtre por `perfis`.
3. Troque seu **Nome de exibição** e clique em **Salvar alterações**.
4. Na lista do Network, clique com o botão direito na requisição `perfis_inseguro?id=eq...` (método `PATCH`) e escolha **Copy → Copy as fetch**.
5. Vá para a aba **Console**.
   - Na primeira vez, o Chrome bloqueia o colar e mostra um aviso. Digite **`allow pasting`** e aperte Enter.
6. Cole o código copiado e, dentro de `"body"`, troque `{"nome":"Seu Nome"}` por **`{"role":"admin"}`**.
   - Troque também `"credentials": "include"` por **`"credentials": "omit"`** (ou apague a linha). Sem isso, o navegador bloqueia por CORS: o Supabase responde `Access-Control-Allow-Origin: *`, e esse curinga não é aceito junto com cookies. O login vai no header `authorization`, não em cookie, então nada se perde.
   - Aperte Enter. Status **204** = deu certo.
7. Atualize a página: seu usuário vira **ADMIN** e o **Financeiro** se abre, mostrando o faturamento confidencial. 🚨
8. Troque o banco para 🟢 **Profissional** e repita: a requisição agora vai para `perfis_seguro`. O banco responde **403 Forbidden**, porque o PostgreSQL só permite UPDATE na coluna `nome`:

```sql
REVOKE UPDATE ON public.perfis_seguro FROM authenticated;
GRANT UPDATE (nome) ON public.perfis_seguro TO authenticated;
```

Com pressa? No painel **Laboratório**, o botão **⚡ Fazer o ataque em 1 clique** faz o mesmo `fetch` e mostra o status HTTP.

**Para mostrar o Financeiro liberado no banco Profissional (admin legítimo)**, rode no SQL Editor:

```sql
UPDATE public.perfis_seguro SET role = 'admin'
WHERE id = (SELECT id FROM auth.users WHERE email = 'loja_a@teste.com');
```

---

## 🤖 Regra para o Cursor

Copie [`.cursor/rules/supabase-guardrails.mdc`](./.cursor/rules/supabase-guardrails.mdc) para a pasta `.cursor/rules/` de qualquer projeto. A partir daí, toda tabela que a IA criar já sai normalizada, com índices e com RLS.

---

## 📁 Estrutura

```text
.cursor/rules/supabase-guardrails.mdc   regra do Cursor
supabase/01..04_*.sql                   todo o "cérebro" do lab
app/composables/useSupabase.ts          cliente supabase-js + login 1 clique
app/composables/useLab.ts               seletor de banco + log das chamadas
app/layouts/default.vue                 menu lateral, topo e painel Laboratório
app/pages/*.vue                         as telas do sistema (vitrine fina)
app/components/*.vue                    login, modal, dashboard financeiro…
nuxt.config.ts                          SPA (ssr: false) + Tailwind
```
