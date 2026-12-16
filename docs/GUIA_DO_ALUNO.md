# 📘 Guia do Aluno: Lab Supabase + IA

Este guia mostra **como usar o sistema para estudar**: onde clicar, o que observar, por que acontece e como testar sozinho no banco.
Para instalar e rodar o projeto, siga primeiro o [README](../README.md).

> **A ideia central:** a IA escreve o código que você pede. Se você não pede critério de banco de dados, ela entrega o "Jeito Vibe-Code": funciona na demo, mas fica lento, perde dados e vaza informação. Aqui você usa **o mesmo sistema** rodando sobre dois bancos diferentes, com **os mesmos 100 mil pedidos**, e vê a diferença na pele.

---

## Sumário

1. [Antes de começar](#1-antes-de-começar)
2. [Conhecendo o sistema](#2-conhecendo-o-sistema)
3. [Formas Normais](#3-formas-normais)
4. [Índices](#4-índices)
5. [Segurança e RLS](#5-segurança-e-rls)
6. [Exercícios práticos no SQL Editor](#6-exercícios-práticos-no-sql-editor)
7. [Perguntas para fixar](#7-perguntas-para-fixar)
8. [Checklist para seus próprios projetos](#8-checklist-para-seus-próprios-projetos)
9. [Glossário](#9-glossário)
10. [Deu problema?](#10-deu-problema)

---

## 1. Antes de começar

- [ ] Projeto criado no Supabase, com **"Confirm email" desligado**
- [ ] Os 4 scripts de `/supabase` executados **na ordem** (`01`, `02`, `03`, `04`)
- [ ] `.env` preenchido e `npm run dev` rodando (ou o link da Vercel aberto)

**Os personagens do lab** (eles aparecem nos desafios):

| Quem | O que tem de especial |
|---|---|
| **TechStore Alpha** (`loja_a`) e **MegaShop Beta** (`loja_b`) | As duas lojas. Uma nunca deveria ver os dados da outra. |
| **João Silva** (cliente #1, Loja A) | Tem ~5.000 pedidos. Bom para ver o custo de dado repetido. |
| **Maria Exclusão** (cliente #500, Loja A) | Tem **um único pedido** (#100000). Bom para ver dado sumindo. |
| **Mouse Gamer** (produto #1) | Vendido em quantidades de 1x, 2x e 3x. Bom para ver conta errada. |

**Como os arquivos se conectam:**

```text
Navegador (Nuxt)  ──supabase-js / fetch──►  API do Supabase  ──►  PostgreSQL
   só mostra                                  (PostgREST)           decide TUDO:
                                                                    RLS, índices,
                                                                    permissões
```

O front não tem nenhuma regra de segurança. Toda a lógica está nos arquivos `.sql`. Leia-os com calma: os comentários explicam cada linha.

---

## 2. Conhecendo o sistema

O **Lojista.app** é um painel de e-commerce como os que você encontra no mercado. Na tela de login, clique em **TechStore Alpha** (Loja A) ou **MegaShop Beta** (Loja B). Se a conta não existir, ela é criada na hora.

```text
┌──────────────┬──────────────────────────────────────────┬────────────────────┐
│ Menu lateral │ Título    [Banco: ● Vibe-Code ● Profissional] [Laboratório] │
│              ├──────────────────────────────────────────┼────────────────────┤
│ Visão geral  │                                          │ Desafios desta tela│
│ Pedidos      │           Tela do sistema                │ Log do banco       │
│ Clientes     │                                          │                    │
│ Produtos     │                                          │                    │
│ Financeiro 🔒│                                          │                    │
│ Minha conta  │                                          │                    │
│ [Trocar|Resetar|Sair]                                   │                    │
└──────────────┴──────────────────────────────────────────┴────────────────────┘
```

| Peça | Para que serve |
|---|---|
| **Seletor "Banco"** (topo) | O coração do lab. Troca o banco que o sistema usa: 🔴 **Vibe-Code** (tabelão, sem índices, sem RLS) ou 🟢 **Profissional**. A linha colorida abaixo do topo lembra qual está ativo. |
| **Laboratório** (painel direito) | **Desafios desta tela:** o roteiro de estudo da página aberta, com os números dos dois bancos lado a lado. **Log do banco:** toda chamada que o sistema fez, com tempo, linhas e o SQL/cURL equivalente. |
| **Selo de desempenho** | Aparece em algumas tabelas, por exemplo `⚡ 0,19 ms no banco · Índice` ou `⚠ 20 ms no banco · Seq Scan`. É o tempo **medido pelo próprio PostgreSQL**. |
| **Trocar / Resetar / Sair** (rodapé do menu) | Trocar de loja, desfazer tudo o que os desafios alteraram, sair. |

> 💡 **Método de estudo:** em cada tela, faça a ação no banco 🔴 **Vibe-Code**, troque para 🟢 **Profissional** e faça de novo. Depois abra o **Log do banco** e compare o que rodou.

> 💡 Faça os desafios **logado como TechStore Alpha (Loja A)**. João e Maria são clientes dela.

---

## 3. Formas Normais

**Analogia:** o tabelão é um caderno onde cada folha de pedido repete o nome e o e-mail do cliente e lista os produtos num texto corrido. Normalizar é ter **uma ficha por cliente, uma por produto e uma por pedido**, ligadas por números (as *chaves estrangeiras*).

### 3.1 1FN: dados atômicos ("um valor por célula")

**Onde:** **Visão geral** → card **"Mouse Gamer vendidos"**.

**Faça:** alterne o seletor de banco e veja o número mudar.

**Observe:**
- 🔴 Vibe-Code: cerca de **14 mil**, mas esse número é a quantidade de **pedidos** que citam o mouse.
- 🟢 Profissional: cerca de **26 mil**, as **unidades** vendidas de verdade.
- O Laboratório mostra os dois lados e o tempo de cada um. O tabelão também demora mais: ele lê o texto de 100 mil linhas procurando "Mouse Gamer".

**Por quê?** Em `itens_texto = 'Mouse Gamer (2x), Teclado Mecânico (1x)'` o "2x" é só texto. O banco não sabe somar. Na tabela `itens_pedido` cada item é uma linha com `quantidade` numérica, então `SUM(quantidade)` funciona.

**Regra:** se você vai somar, filtrar ou contar itens, eles precisam de **uma linha cada** numa tabela filha.

### 3.2 2FN: anomalia de inserção

**Onde:** **Produtos**.

**Faça:**
1. No 🔴 Vibe-Code a tela diz "Nenhum catálogo de produtos". Clique em **Novo produto** e tente salvar a "Webcam 4K".
2. Troque para 🟢 Profissional e salve de novo.

**Observe:** no tabelão não há onde salvar: seria preciso inventar um pedido falso. No profissional a Webcam ganha um código na hora e aparece no catálogo.

**Por quê?** No tabelão, `categoria_principal` e `fornecedor_produto` são **do produto**, mas estão grudados no **pedido**. Então o produto só existe se alguém comprou.

### 3.3 3FN: anomalia de atualização

**Onde:** **Clientes**.

**Faça:** busque `João`, clique em **Editar**, troque o e-mail para `joao.novo@email.com` e salve. Faça nos dois bancos.

**Observe a notificação:**
- 🔴 Vibe-Code: **~5.000 registros alterados**. O e-mail está copiado em cada pedido do João. Se uma escrita falhar no meio, ele fica com dois e-mails diferentes no sistema.
- 🟢 Profissional: **1 registro alterado** em `clientes`. Todos os pedidos apontam para ela.

### 3.4 3FN: anomalia de exclusão

**Onde:** **Pedidos** e depois **Clientes**.

**Faça:**
1. No 🔴 Vibe-Code, em **Pedidos**, busque `Maria` e exclua o pedido **#100000** (ícone de lixeira no fim da linha).
2. Vá em **Clientes** e busque `Maria`: **nenhum cliente encontrado**. Apagar o pedido apagou a cliente **para sempre**.
3. Repita no 🟢 Profissional: o pedido some, mas a Maria **continua** em Clientes. Só o pedido (e seus itens, via `ON DELETE CASCADE`) foi apagado.

Use **Resetar** (menu lateral) para recriar o pedido da Maria.

**Por quê?** No tabelão a tela de Clientes "descobre" os clientes lendo os pedidos. Sem pedido, não há cliente.

**Regra:** dados de entidades diferentes (cliente, loja, produto) **não se repetem** em tabelas de movimento (pedidos). Eles ficam na tabela deles e são referenciados por `FOREIGN KEY`.

### 3.5 Peso em disco

**Onde:** **Visão geral** → card **"Uso do banco"** e o bloco "Peso em disco" no Laboratório.

**Observe com atenção. O resultado surpreende:**
- **Só os dados:** o normalizado é um pouco menor (não repete texto).
- **Dados + índices:** o normalizado fica **maior**, porque tem vários índices.

**Lição:** normalizar não é "para economizar disco". É para **não corromper dados**. E índice tem custo, assunto da próxima seção.

---

## 4. Índices

**Analogia:** procurar um assunto num livro **sem índice remissivo** obriga você a ler página por página (*Seq Scan*). **Com índice**, você vai direto à página certa (*Index Scan*).

### 4.1 Filtro de dashboard (B-Tree composto)

**Onde:** **Visão geral** → tabela **"Pedidos pagos recentes"** e o selo de desempenho ao lado do título.

A consulta é a mesma nos dois bancos:

```sql
SELECT * FROM ... WHERE loja_id = 'loja_a' AND status = 'pago'
ORDER BY criado_em DESC LIMIT 20;
```

**Observe** (no selo e no bloco "Índice B-Tree composto" do Laboratório):
- 🔴 `Seq Scan`: lê as 100 mil linhas, **descarta ~70 mil**, ordena o resto e só então pega 20. Algo como 20 ms.
- 🟢 `Index Scan` em `idx_pedidos_pro_busca`: vai direto às 20 linhas, já em ordem. Algo como 0,2 ms, **dezenas de vezes mais rápido**.
- O card **"Carregamento do painel"** mostra o mesmo tempo, como um sistema real mostraria.

**Por quê?** O índice `(loja_id, status, criado_em DESC)` segue **a mesma ordem do WHERE e do ORDER BY**. A ordem das colunas importa: primeiro as de igualdade (`=`), depois a de ordenação.

**Como ler o plano** (Laboratório → "Ver os planos de execução"):

```text
-> Limit (linhas: 20)
   -> Sort (linhas: 20)
      -> Seq Scan em pedidos_vibe (linhas: 29999) [descartadas pelo filtro: 70001]
```

Leia **de baixo para cima**: o Postgres faz o scan, depois ordena, depois limita. O número de **"descartadas"** é o desperdício.

| Termo no plano | Tradução |
|---|---|
| `Seq Scan` | Leu a tabela inteira |
| `Index Scan` | Usou o índice e foi direto às linhas |
| `Bitmap Index Scan` + `Bitmap Heap Scan` | Usou o índice para marcar as páginas e depois buscou só elas |
| `Sort` | Precisou ordenar em memória (o índice certo evita isso) |
| `buffers hit / read` | Páginas de 8 KB lidas da memória / do disco |

### 4.2 Barra de pesquisa `ILIKE '%termo%'` (GIN + pg_trgm)

**Onde:** **Clientes** → campo de busca. Com 3 letras ou mais aparece o selo de desempenho.

**Faça:** busque `Silva`, depois `Exclusão`.

**Observe:**
- Com **"Silva"** o tabelão pode **ganhar**. O `LIMIT 20` manda parar assim que achar 20, e "Silva" aparece logo nas primeiras páginas.
- Com **"Exclusão"** (raro), o tabelão lê **as 100 mil linhas** para achar 1. O índice GIN acha na hora.

**Lição importante:** um benchmark só vale com **dados e buscas realistas**. Usuário de verdade busca coisas específicas.

**Por que o B-Tree comum não serve aqui?** Um `%` no **início** é como procurar no dicionário palavras que *terminam* em "silva": a ordem alfabética não ajuda. O `pg_trgm` quebra o texto em pedaços de 3 letras (`sil`, `ilv`, `lva`) e o índice GIN encontra esses pedaços.

```sql
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE INDEX idx_clientes_nome_trgm ON clientes USING gin (nome gin_trgm_ops);
```

> ℹ️ Com só 500 clientes, o Postgres preferiria ler a tabela inteira (é minúscula). A função de medição desliga o Seq Scan nessa consulta para mostrar o índice funcionando como funcionaria em escala.

### 4.3 Por que não indexar tudo?

| ✅ Ganha | ❌ Paga |
|---|---|
| `SELECT` rápido | Cada `INSERT`/`UPDATE`/`DELETE` precisa atualizar **todos** os índices |
| | Ocupa disco (veja o card "Uso do banco") |

**Regra prática:** indexe **chaves estrangeiras** e as colunas que aparecem de verdade no `WHERE` e no `ORDER BY` das telas mais usadas.

---

## 5. Segurança e RLS

**Fato que muita gente não sabe:** a `anon_key` do Supabase **fica no navegador**. Qualquer visitante pode copiá-la (F12) e chamar sua API direto, ignorando seus botões, `v-if` e filtros. Quem protege os dados é o **RLS (Row Level Security)** no banco.

**Analogia:** o RLS é o porteiro do prédio. Não adianta esconder a porta (`v-if`): o porteiro confere o crachá de **cada pessoa em cada andar**.

### 5.1 Vazamento entre lojas (multi-tenant)

**Onde:** **Pedidos** → Laboratório → **"🚨 Pedir pedidos da outra loja"**.

A lista de Pedidos filtra `loja_id = 'loja_a'`, mas esse filtro está **no navegador**. O botão faz o que um curioso faria: repete a requisição pedindo a outra loja.

**Observe:**
- `pedidos_vibe` (RLS desligado) devolve nomes e valores da **concorrente**.
- `pedidos_pro` devolve **0 registros**. O front pediu a outra loja, mas a policy do banco só libera a sua:

```sql
CREATE POLICY "pedidos_select_minha_loja" ON pedidos_pro
  FOR SELECT TO authenticated
  USING (loja_id = (SELECT public.minha_loja_id()));
```

**Detalhes que fazem diferença:**
- `(SELECT auth.uid())` entre parênteses faz o Postgres calcular o usuário **uma vez por consulta**, não uma vez por linha. Fica muito mais rápido.
- `minha_loja_id()` é uma função auxiliar que deixa as policies curtas e reaproveitáveis.

**Teste extra:** use **Trocar** (menu lateral) para entrar na MegaShop Beta e tente excluir pedidos ou editar clientes da TechStore pelo banco Profissional. O banco não deixa.

### 5.2 Escalonamento de privilégio: virando admin pelo navegador

**Onde:** **Minha conta** e **Financeiro** (o item do menu tem um cadeado 🔒).

O perfil do banco Vibe-Code tem RLS ligado, mas a policy diz apenas "cada um edita a própria linha". Ela não diz **quais colunas**. Então o usuário pode editar o próprio `role`.

**Passo a passo do ataque (faça você mesmo, no banco 🔴 Vibe-Code):**

1. Abra **Minha conta** e aperte **F12 → Network**.
2. Troque seu **Nome de exibição** e clique em **Salvar alterações**.
3. Clique com o botão direito no `PATCH perfis_inseguro?id=eq...` → **Copy → Copy as fetch**.
4. Na aba **Console**, digite `allow pasting` e aperte Enter (só na primeira vez).
5. Cole o código, troque `{"nome":"..."}` por `{"role":"admin"}` e **troque `"credentials": "include"` por `"credentials": "omit"`** (senão dá erro de CORS). Aperte Enter.
6. Atualize a página: o selo do seu usuário vira **ADMIN**, o cadeado some e o **Financeiro** abre com o faturamento confidencial e o aviso "🚨 Invasão bem-sucedida".
7. Troque para 🟢 Profissional e repita: o `PATCH` em `perfis_seguro` volta **403 Forbidden**. ✅

Com pressa? O Laboratório tem o botão **⚡ Fazer o ataque em 1 clique**, que mostra o status HTTP. Para voltar a ser `user`, use **↺ Voltar meu cargo para user** ou **Resetar**.

**A defesa: permissão por coluna, no próprio Postgres:**

```sql
REVOKE UPDATE ON public.perfis_seguro FROM authenticated;
GRANT UPDATE (nome) ON public.perfis_seguro TO authenticated;
```

**Lição extra:** no banco Vibe-Code, o cadeado do Financeiro era só um `v-if` no front. A tabela `faturamento_sem_rls` **sempre esteve aberta** pela API. Para provar, com seu `role` ainda como `user`:

1. Copie de novo o `PATCH` do *Salvar alterações* com **Copy as fetch**.
2. No Console, troque o endereço `.../perfis_inseguro?id=eq...` por `.../faturamento_sem_rls?select=*`.
3. Troque `"method": "PATCH"` por `"method": "GET"`, apague a linha `"body"` e troque `"credentials": "include"` por `"omit"`.
4. Acrescente `.then(r => r.json()).then(console.table)` no final e aperte Enter.

Os 5 meses de faturamento aparecem, mesmo com o painel "trancado". Faça o mesmo com `faturamento_seguro`: volta uma lista vazia `[]`.

---

## 6. Exercícios práticos no SQL Editor

Faça no **SQL Editor** do Supabase. Cada exercício diz como **desfazer**.

### Exercício 1: dar um índice ao tabelão
```sql
CREATE INDEX idx_vibe_busca ON public.pedidos_vibe (loja_id, status, criado_em DESC);
```
Abra a **Visão geral** no banco 🔴 Vibe-Code. O selo de "Pedidos pagos recentes" passou a mostrar `Índice`?
**Desfazer:** `DROP INDEX public.idx_vibe_busca;`

### Exercício 2: a ordem das colunas importa
```sql
CREATE INDEX idx_vibe_errado ON public.pedidos_vibe (criado_em DESC, status, loja_id);
EXPLAIN ANALYZE
SELECT * FROM public.pedidos_vibe
WHERE loja_id = 'loja_a' AND status = 'pago'
ORDER BY criado_em DESC LIMIT 20;
```
Compare as "Rows Removed by Filter" com o índice do exercício 1.
**Desfazer:** `DROP INDEX public.idx_vibe_errado;`

### Exercício 3: trigramas no tabelão
```sql
CREATE INDEX idx_vibe_nome_trgm ON public.pedidos_vibe USING gin (cliente_nome gin_trgm_ops);
```
Em **Clientes**, no banco 🔴 Vibe-Code, busque "Exclusão". Depois rode `SELECT pg_size_pretty(pg_relation_size('idx_vibe_nome_trgm'));` e veja quanto o índice custou em disco.
**Desfazer:** `DROP INDEX public.idx_vibe_nome_trgm;`

### Exercício 4: consertar o perfil inseguro
```sql
REVOKE UPDATE ON public.perfis_inseguro FROM authenticated;
GRANT UPDATE (nome) ON public.perfis_inseguro TO authenticated;
```
Clique em **Resetar** e tente o ataque de novo no banco 🔴 Vibe-Code. Deu 403?
**Desfazer:** `GRANT UPDATE ON public.perfis_inseguro TO authenticated;`

### Exercício 5: RLS sem policy bloqueia tudo
```sql
ALTER TABLE public.pedidos_vibe ENABLE ROW LEVEL SECURITY;
```
Abra **Pedidos** no banco 🔴 Vibe-Code. Aparece algum pedido? E o botão de pedir os da outra loja? **RLS ligado sem nenhuma policy = ninguém vê nada.** Agora crie a policy:
```sql
CREATE POLICY "vibe_minha_loja" ON public.pedidos_vibe
  FOR SELECT TO authenticated
  USING (loja_id = (SELECT public.minha_loja_id()));
```
**Desfazer:**
```sql
DROP POLICY "vibe_minha_loja" ON public.pedidos_vibe;
ALTER TABLE public.pedidos_vibe DISABLE ROW LEVEL SECURITY;
```

### Exercício 6: auditoria, quais tabelas estão sem RLS?
Use isto em **qualquer** projeto seu:
```sql
SELECT relname AS tabela, relrowsecurity AS rls_ligado
FROM pg_class
WHERE relnamespace = 'public'::regnamespace AND relkind = 'r'
ORDER BY rls_ligado, tabela;
```

### Exercício 7: ser admin de verdade
```sql
UPDATE public.perfis_seguro SET role = 'admin'
WHERE id = (SELECT id FROM auth.users WHERE email = 'loja_a@teste.com');
```
Atualize a página e abra o **Financeiro** no banco 🟢 Profissional: ele abre com o selo "✅ Admin Legítimo". Repare que só quem tem acesso ao banco consegue fazer isso.
**Desfazer:** botão **Resetar** (menu lateral).

---

## 7. Perguntas para fixar

1. Por que `COUNT(*)` no tabelão deu um número diferente de `SUM(quantidade)`? Qual forma normal resolve?
2. Cite uma anomalia de **inserção**, uma de **atualização** e uma de **exclusão** que você viu no lab.
3. Se o normalizado ocupa mais disco (com índices), por que ele ainda é a escolha certa?
4. Por que `ILIKE 'Silva%'` pode usar B-Tree, mas `ILIKE '%Silva%'` não?
5. Por que a busca por "Silva" às vezes é mais rápida no tabelão? O que isso ensina sobre benchmarks?
6. Esconder um botão com `v-if` protege os dados? Por quê?
7. O perfil inseguro **tinha** RLS ligado. Então por que o ataque funcionou?
8. Qual a diferença entre o que o **RLS** controla e o que o **GRANT** controla?
9. Por que usar `(SELECT auth.uid())` em vez de `auth.uid()` direto na policy?

<details>
<summary>Respostas resumidas</summary>

1. "Mouse Gamer (2x)" é texto. O banco só sabe contar as linhas. A **1FN** (um item por linha, com `quantidade` numérica) resolve.
2. Inserção: não dá para cadastrar produto sem venda. Atualização: trocar o e-mail reescreve ~5.000 linhas. Exclusão: apagar o pedido apagou a Maria.
3. Porque o objetivo é **integridade** (não perder nem corromper dados). O custo de disco vem dos índices, que compram velocidade.
4. O B-Tree é ordenado pelo **começo** do texto. Com `%` no início não há "começo" conhecido.
5. O `LIMIT 20` para cedo quando o termo é comum. Teste sempre com casos realistas e com o pior caso.
6. Não. A API continua aberta, e qualquer um chama direto com a `anon_key`.
7. A policy limitava **quais linhas**, mas não **quais colunas**. O usuário editou a própria linha, inclusive o `role`.
8. **RLS** = quais **linhas**. **GRANT** = quais **comandos** e **colunas**.
9. Com o subselect, o Postgres calcula o valor uma vez por consulta em vez de uma vez por linha.

</details>

---

## 8. Checklist para seus próprios projetos

Antes de publicar qualquer app com Supabase:

- [ ] Nenhuma coluna guarda **lista** de coisas que preciso somar ou filtrar (1FN)
- [ ] Dados de cliente/produto/loja **não se repetem** em tabelas de pedidos (2FN/3FN)
- [ ] Toda **chave estrangeira** tem índice
- [ ] As consultas das telas principais têm índice com a **ordem certa** de colunas
- [ ] Buscas `ILIKE '%...%'` usam **pg_trgm + GIN**
- [ ] **100% das tabelas** com RLS ligado (Exercício 6)
- [ ] Colunas sensíveis (`role`, `plano`, `is_admin`) **não podem** ser editadas pelo próprio usuário
- [ ] Testei a API **direto pelo Console**, não só pelos botões da tela
- [ ] Copiei [`.cursor/rules/supabase-guardrails.mdc`](../.cursor/rules/supabase-guardrails.mdc) para o projeto, para a IA seguir essas regras sozinha

---

## 9. Glossário

| Termo | Em português claro |
|---|---|
| **Normalização (1FN, 2FN, 3FN)** | Regras para cada informação morar num lugar só |
| **Chave estrangeira (FK)** | Coluna que aponta para a linha de outra tabela (ex.: `cliente_id`) |
| **Índice B-Tree** | Índice remissivo ordenado. Ótimo para `=`, `<`, `>`, `ORDER BY` e `LIKE 'abc%'` |
| **Índice GIN + pg_trgm** | Índice de pedaços de 3 letras. Ótimo para `ILIKE '%abc%'` |
| **Seq Scan** | Ler a tabela inteira, linha por linha |
| **EXPLAIN ANALYZE** | Pede ao Postgres para rodar a consulta e contar **como** fez e quanto demorou |
| **RLS** | Regra no banco que decide quais **linhas** cada usuário vê ou altera |
| **Policy** | Uma regra de RLS (ex.: "só vê pedidos da sua loja") |
| **GRANT / REVOKE** | Dar / tirar permissão de **comandos e colunas** |
| **anon_key** | Chave pública do Supabase. Fica no navegador e **não é segredo** |
| **SECURITY DEFINER** | Função que roda com a permissão de quem a criou (use com cuidado) |
| **Multi-tenant** | Vários clientes (lojas) no mesmo banco, cada um vendo só o seu |

---

## 10. Deu problema?

| Sintoma | Solução |
|---|---|
| Console: `blocked by CORS policy ... must not be the wildcard '*' when the request's credentials mode is 'include'` | No código colado, troque `"credentials": "include"` por `"credentials": "omit"` |
| Console: `401` / `JWT expired` | O token copiado venceu (dura ~1h). Salve o perfil de novo e copie um fetch novo |
| Atacou e nada mudou na tela | Aperte **F5**: o perfil só é lido ao carregar a página |
| "Conta criada, mas sem sessão" | Desligue **Confirm email** em Authentication → Providers → Email |
| Login dá erro de e-mail inválido | Seu projeto pode bloquear o domínio `teste.com`. Troque os e-mails em `app/components/LoginScreen.vue` e `app/layouts/default.vue` (mantenha `loja_b` no e-mail da Loja B) |
| O usuário aparece com `—` no menu lateral | Seu perfil não existe. Clique em **Resetar** (ele recria) |
| Desafios do João/Maria não acham ninguém | Você está na MegaShop Beta. Use **Trocar** para ir à TechStore Alpha |
| `permission denied for function ...` | Faça login. As funções de medição só rodam para usuários autenticados |
| `relation ... does not exist` | Algum script não rodou. Execute `01` a `04` de novo, **na ordem** |
| Tela "Falta configurar o Supabase" | Preencha o `.env` e reinicie o `npm run dev` |
| Os números estão diferentes deste guia | Normal! Os tempos variam com o servidor. Compare **a proporção** entre os dois bancos |
| Dados alterados continuam na tela depois de Resetar | Recarregue a página (F5) |
