-- =====================================================================
-- 04 · RPCs DIDÁTICAS
-- Funções chamadas pelo front com supabase.rpc('nome').
-- • Queries fixas: o usuário nunca manda SQL, só parâmetros (sem SQL Injection).
-- • SECURITY DEFINER: medem a tabela inteira (100k linhas), sem o filtro do RLS.
-- • Os números vêm do próprio PostgreSQL (EXPLAIN ANALYZE / clock_timestamp).
-- =====================================================================

-- ---------------------------------------------------------------------
-- Auxiliares: transformam o EXPLAIN em JSON e texto fáceis de exibir.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._resumir_plano(p jsonb, nivel int DEFAULT 0)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
SET search_path = public
AS $$
DECLARE
  r     text;
  filho jsonb;
BEGIN
  r := repeat('   ', nivel) || '-> ' || (p->>'Node Type')
       || COALESCE(' em ' || (p->>'Relation Name'), '')
       || COALESCE(' usando ' || (p->>'Index Name'), '')
       || format(' (linhas: %s, tempo: %s ms)', p->>'Actual Rows', p->>'Actual Total Time')
       || COALESCE(' [descartadas pelo filtro: ' || (p->>'Rows Removed by Filter') || ']', '')
       || COALESCE(' [descartadas na rechecagem: ' || (p->>'Rows Removed by Index Recheck') || ']', '');
  FOR filho IN SELECT * FROM jsonb_array_elements(COALESCE(p->'Plans', '[]'::jsonb)) LOOP
    r := r || E'\n' || public._resumir_plano(filho, nivel + 1);
  END LOOP;
  RETURN r;
END;
$$;

CREATE OR REPLACE FUNCTION public._extrair_benchmark(tabela text, explain_json json)
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
SET search_path = public
AS $$
  WITH RECURSIVE raiz AS (
    SELECT (explain_json::jsonb)->0 AS e
  ), nos(n, prof) AS (
    SELECT e->'Plan', 0 FROM raiz
    UNION ALL
    SELECT c, prof + 1
    FROM nos, jsonb_array_elements(COALESCE(nos.n->'Plans', '[]'::jsonb)) c
  )
  SELECT jsonb_build_object(
    'tabela',            tabela,
    'execution_time_ms', round(((SELECT e->>'Execution Time' FROM raiz))::numeric, 3),
    'scan_type',         (SELECT string_agg(n->>'Node Type', ' → ' ORDER BY prof)
                            FROM nos WHERE n->>'Node Type' LIKE '%Scan%'),
    'index_name',        (SELECT n->>'Index Name' FROM nos
                            WHERE n ? 'Index Name' ORDER BY prof LIMIT 1),
    'rows_returned',     (SELECT (n->>'Actual Rows')::bigint FROM nos WHERE prof = 0),
    'rows_removed',      (SELECT COALESCE(sum(COALESCE((n->>'Rows Removed by Filter')::bigint, 0)
                                            + COALESCE((n->>'Rows Removed by Index Recheck')::bigint, 0)), 0)
                            FROM nos),
    'buffers_hit',       (SELECT (n->>'Shared Hit Blocks')::bigint  FROM nos WHERE prof = 0),
    'buffers_read',      (SELECT (n->>'Shared Read Blocks')::bigint FROM nos WHERE prof = 0),
    'plano_resumo',      (SELECT public._resumir_plano(e->'Plan') FROM raiz)
  );
$$;

-- ---------------------------------------------------------------------
-- 1) Peso em disco: tabelão vs. tabelas normalizadas
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.comparar_tamanho_tabelas()
RETURNS json
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_dados   bigint := pg_relation_size('public.pedidos_vibe');
  v_total   bigint := pg_total_relation_size('public.pedidos_vibe');
  p_dados   bigint;
  p_total   bigint;
BEGIN
  SELECT sum(pg_relation_size(t)), sum(pg_total_relation_size(t))
    INTO p_dados, p_total
  FROM unnest(ARRAY['public.lojas','public.clientes','public.produtos',
                    'public.pedidos_pro','public.itens_pedido']::regclass[]) AS t;

  RETURN json_build_object(
    -- "dados" = só as linhas; "total" = linhas + índices + TOAST
    'vibe', json_build_object(
      'tabela', 'pedidos_vibe',
      'dados_bytes', v_dados, 'dados_pretty', pg_size_pretty(v_dados),
      'total_bytes', v_total, 'total_pretty', pg_size_pretty(v_total)),
    'pro', json_build_object(
      'tabela', 'lojas + clientes + produtos + pedidos_pro + itens_pedido',
      'dados_bytes', p_dados, 'dados_pretty', pg_size_pretty(p_dados),
      'total_bytes', p_total, 'total_pretty', pg_size_pretty(p_total)),
    -- positivo = o normalizado ocupa menos; negativo = ocupa mais
    'economia_dados_pct', round(100.0 * (v_dados - p_dados) / NULLIF(v_dados, 0), 1),
    'economia_total_pct', round(100.0 * (v_total - p_total) / NULLIF(v_total, 0), 1)
  );
END;
$$;

-- ---------------------------------------------------------------------
-- 2) 1FN: quantos "Mouse Gamer" foram vendidos?
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.comparar_1fn_mouse_gamer()
RETURNS json
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  t0 timestamptz;
  t1 timestamptz;
  v_pedidos   bigint;
  n_unidades  bigint;
  n_pedidos   bigint;
  ms_vibe     numeric;
  ms_pro      numeric;
BEGIN
  -- Tabelão: só dá pra contar LINHAS que mencionam o produto (o "2x" fica perdido no texto)
  t0 := clock_timestamp();
  SELECT count(*) INTO v_pedidos
  FROM public.pedidos_vibe WHERE itens_texto ILIKE '%Mouse Gamer%';
  t1 := clock_timestamp();
  ms_vibe := round((extract(epoch FROM t1 - t0) * 1000)::numeric, 3);

  -- 1FN: quantidade é número, então SUM funciona
  t0 := clock_timestamp();
  SELECT COALESCE(sum(quantidade), 0), count(DISTINCT pedido_id) INTO n_unidades, n_pedidos
  FROM public.itens_pedido WHERE produto_id = 1;
  t1 := clock_timestamp();
  ms_pro := round((extract(epoch FROM t1 - t0) * 1000)::numeric, 3);

  RETURN json_build_object(
    'vibe', json_build_object(
      'resultado', v_pedidos, 'o_que_contou', 'pedidos (linhas)', 'tempo_ms', ms_vibe,
      'sql', 'SELECT count(*) FROM pedidos_vibe WHERE itens_texto ILIKE ''%Mouse Gamer%'';'),
    'pro', json_build_object(
      'resultado', n_unidades, 'pedidos', n_pedidos, 'o_que_contou', 'unidades vendidas', 'tempo_ms', ms_pro,
      'sql', 'SELECT sum(quantidade) FROM itens_pedido WHERE produto_id = 1;'),
    'diferenca_unidades', n_unidades - v_pedidos
  );
END;
$$;

-- ---------------------------------------------------------------------
-- 3) Índice B-Tree composto: filtro típico de dashboard
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.benchmark_indices_btree()
RETURNS json
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = public
-- sem paralelismo: deixa o plano simples de ler e as medições comparáveis
SET max_parallel_workers_per_gather = 0
AS $$
DECLARE
  q_vibe text := 'SELECT * FROM public.pedidos_vibe WHERE loja_id = ''loja_a'' AND status = ''pago'' ORDER BY criado_em DESC LIMIT 20';
  q_pro  text := 'SELECT * FROM public.pedidos_pro  WHERE loja_id = ''loja_a'' AND status = ''pago'' ORDER BY criado_em DESC LIMIT 20';
  e_vibe json;
  e_pro  json;
BEGIN
  EXECUTE 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) ' || q_vibe INTO e_vibe;
  EXECUTE 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) ' || q_pro  INTO e_pro;
  RETURN json_build_object(
    'vibe', public._extrair_benchmark('pedidos_vibe', e_vibe) || jsonb_build_object('sql', q_vibe),
    'pro',  public._extrair_benchmark('pedidos_pro',  e_pro)  || jsonb_build_object('sql', q_pro)
  );
END;
$$;

-- ---------------------------------------------------------------------
-- 4) Índice GIN + pg_trgm: barra de pesquisa ILIKE '%termo%'
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.benchmark_indices_trigram(termo text)
RETURNS json
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = public
SET max_parallel_workers_per_gather = 0
AS $$
DECLARE
  padrao text;
  q_vibe text;
  q_pro  text;
  e_vibe json;
  e_pro  json;
BEGIN
  termo := btrim(COALESCE(termo, ''));
  IF length(termo) < 3 OR length(termo) > 50 THEN
    RAISE EXCEPTION 'Digite entre 3 e 50 caracteres (trigramas precisam de pelo menos 3 letras).';
  END IF;
  padrao := '%' || termo || '%';

  -- %L = literal com aspas escapadas pelo próprio Postgres: o termo nunca vira SQL.
  q_vibe := format('SELECT id, cliente_nome FROM public.pedidos_vibe WHERE cliente_nome ILIKE %L LIMIT 20', padrao);
  q_pro  := format('SELECT id, nome FROM public.clientes WHERE nome ILIKE %L LIMIT 20', padrao);

  EXECUTE 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) ' || q_vibe INTO e_vibe;

  -- Com só 500 clientes o Postgres preferiria ler a tabela toda (é minúscula).
  -- Desligamos o Seq Scan só aqui para mostrar o índice GIN em ação, como seria em escala.
  PERFORM set_config('enable_seqscan', 'off', true);
  EXECUTE 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) ' || q_pro INTO e_pro;
  PERFORM set_config('enable_seqscan', 'on', true);

  RETURN json_build_object(
    'termo', termo,
    'vibe', public._extrair_benchmark('pedidos_vibe', e_vibe) || jsonb_build_object('sql', q_vibe),
    'pro',  public._extrair_benchmark('clientes',     e_pro)  || jsonb_build_object('sql', q_pro)
  );
END;
$$;

-- ---------------------------------------------------------------------
-- 5) Resetar o laboratório para a próxima demonstração
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.resetar_lab()
RETURNS json
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  -- Perfis do usuário logado: recria se faltar e volta para "user"
  IF v_uid IS NOT NULL THEN
    INSERT INTO public.perfis_inseguro (id, nome, role, loja_id)
    SELECT id, COALESCE(split_part(email, '@', 1), 'Usuário'), 'user',
           CASE WHEN email ILIKE '%loja_b%' THEN 'loja_b' ELSE 'loja_a' END
    FROM auth.users WHERE id = v_uid
    ON CONFLICT (id) DO NOTHING;
    INSERT INTO public.perfis_seguro (id, nome, role, loja_id)
    SELECT id, COALESCE(split_part(email, '@', 1), 'Usuário'), 'user',
           CASE WHEN email ILIKE '%loja_b%' THEN 'loja_b' ELSE 'loja_a' END
    FROM auth.users WHERE id = v_uid
    ON CONFLICT (id) DO NOTHING;

    UPDATE public.perfis_inseguro SET role = 'user' WHERE id = v_uid;
    UPDATE public.perfis_seguro   SET role = 'user' WHERE id = v_uid;
  END IF;

  -- E-mail do João Silva
  UPDATE public.clientes     SET email = 'joao@email.com'         WHERE id = 1 AND email <> 'joao@email.com';
  UPDATE public.pedidos_vibe SET cliente_email = 'joao@email.com' WHERE cliente_id = 1 AND cliente_email <> 'joao@email.com';

  -- Pedido único da Maria Exclusão (#100000)
  IF NOT EXISTS (SELECT 1 FROM public.pedidos_pro WHERE id = 100000) THEN
    INSERT INTO public.pedidos_pro (id, loja_id, cliente_id, status, valor_total, criado_em)
    VALUES (100000, 'loja_a', 500, 'pendente', 89.90, now() - interval '3 days');
    INSERT INTO public.itens_pedido (pedido_id, produto_id, quantidade, preco_unitario)
    VALUES (100000, 6, 1, 89.90);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.pedidos_vibe WHERE id = 100000) THEN
    INSERT INTO public.pedidos_vibe (id, loja_id, loja_nome, cliente_id, cliente_nome, cliente_email,
                                     itens_texto, categoria_principal, fornecedor_produto,
                                     status, valor_total, criado_em)
    VALUES (100000, 'loja_a', 'TechStore Alpha', 500, 'Maria Exclusão', 'maria.unica@email.com',
            'Mousepad XL (1x)', 'Acessórios', 'LogiPro', 'pendente', 89.90, now() - interval '3 days');
  END IF;

  -- Produtos de teste da demo de 2FN
  DELETE FROM public.produtos WHERE id > 10;
  PERFORM setval(pg_get_serial_sequence('public.produtos', 'id'), 10);

  RETURN json_build_object('ok', true, 'resetado_em', now());
END;
$$;

-- Benchmarks: liberados para quem estiver logado. Reset: idem.
REVOKE EXECUTE ON FUNCTION public.comparar_tamanho_tabelas()          FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.comparar_1fn_mouse_gamer()          FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.benchmark_indices_btree()           FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.benchmark_indices_trigram(text)     FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.resetar_lab()                       FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION public.comparar_tamanho_tabelas()          TO authenticated;
GRANT  EXECUTE ON FUNCTION public.comparar_1fn_mouse_gamer()          TO authenticated;
GRANT  EXECUTE ON FUNCTION public.benchmark_indices_btree()           TO authenticated;
GRANT  EXECUTE ON FUNCTION public.benchmark_indices_trigram(text)     TO authenticated;
GRANT  EXECUTE ON FUNCTION public.resetar_lab()                       TO authenticated;
