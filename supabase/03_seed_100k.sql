-- =====================================================================
-- 03 · MASSA DE DADOS (100.000 pedidos espelhados nos dois cenários)
-- Tudo determinístico (sem random()): todo mundo vê os mesmos números.
-- Roda em poucos segundos no SQL Editor do plano gratuito.
-- =====================================================================

TRUNCATE public.itens_pedido, public.pedidos_pro, public.clientes,
         public.produtos, public.lojas, public.pedidos_vibe
  RESTART IDENTITY CASCADE;

-- 1) Lojas ------------------------------------------------------------
INSERT INTO public.lojas (id, nome) VALUES
  ('loja_a', 'TechStore Alpha'),
  ('loja_b', 'MegaShop Beta');

-- 2) Produtos (10) -----------------------------------------------------
INSERT INTO public.produtos (id, nome, categoria, fornecedor, preco) VALUES
  (1,  'Mouse Gamer',      'Periféricos',   'LogiPro',    199.90),
  (2,  'Teclado Mecânico', 'Periféricos',   'KeyMaster',  349.90),
  (3,  'Headset 7.1',      'Áudio',         'SoundWave',  279.90),
  (4,  'Monitor 27"',      'Monitores',     'ViewMax',   1499.00),
  (5,  'Webcam HD',        'Periféricos',   'CamTech',    249.90),
  (6,  'Mousepad XL',      'Acessórios',    'LogiPro',     89.90),
  (7,  'Cadeira Gamer',    'Móveis',        'ErgoSeat',  1299.00),
  (8,  'SSD 1TB',          'Armazenamento', 'FlashCore',  459.90),
  (9,  'Hub USB-C',        'Acessórios',    'ConnectX',   159.90),
  (10, 'Microfone USB',    'Áudio',         'SoundWave',  389.90);

-- 3) Clientes (500) ----------------------------------------------------
INSERT INTO public.clientes (id, loja_id, nome, email) VALUES
  (1, 'loja_a', 'João Silva', 'joao@email.com');

-- #2..#499: id par → loja_a, ímpar → loja_b. Vários "Silva" e "Souza".
INSERT INTO public.clientes (id, loja_id, nome, email)
SELECT i,
       CASE WHEN i % 2 = 0 THEN 'loja_a' ELSE 'loja_b' END,
       (ARRAY['Ana','Bruno','Carla','Diego','Elisa','Felipe','Gabriela','Hugo','Isabela','Jorge',
              'Karina','Lucas','Mariana','Nicolas','Olívia','Paulo','Renata','Sérgio','Tatiana','Vitor'])[1 + i % 20]
       || ' ' ||
       (ARRAY['Silva','Souza','Oliveira','Santos','Pereira','Silva','Costa','Souza','Almeida','Lima'])[1 + (i / 20) % 10],
       'cliente' || i || '@email.com'
FROM generate_series(2, 499) AS i;

INSERT INTO public.clientes (id, loja_id, nome, email) VALUES
  (500, 'loja_a', 'Maria Exclusão', 'maria.unica@email.com');

-- 4) Pedidos -----------------------------------------------------------
-- Tabela temporária com a "receita" de cada pedido; dela saem os dois cenários.
DROP TABLE IF EXISTS _seed;
CREATE TEMP TABLE _seed AS
SELECT s.*,
       -- 2º item só em pedidos pares, sempre diferente do 1º
       CASE WHEN s.id % 2 = 0 THEN 1 + ((s.p1 - 1) + 1 + (s.id % 9)) % 10 END AS p2,
       CASE WHEN s.id % 2 = 0 THEN 1 + (s.id / 2) % 2 END                    AS q2
FROM (
  SELECT i AS id,
         c.cliente_id,
         CASE WHEN c.cliente_id = 1 OR c.cliente_id % 2 = 0 THEN 'loja_a' ELSE 'loja_b' END AS loja_id,
         CASE WHEN (i * 7) % 10 < 6 THEN 'pago'
              WHEN (i * 7) % 10 < 9 THEN 'pendente'
              ELSE 'cancelado' END AS status,
         now() - ((i * 7919) % 525600) * interval '1 minute' AS criado_em,   -- últimos 365 dias
         1 + (i * 13) % 10 AS p1,
         1 + i % 3         AS q1                                              -- 1x, 2x ou 3x
  FROM generate_series(1, 99999) AS i
  -- 1 a cada 20 pedidos é do João (~5.000); o resto vai para os clientes 2..499
  CROSS JOIN LATERAL (SELECT CASE WHEN i % 20 = 0 THEN 1 ELSE 2 + i % 498 END AS cliente_id) c
) s
UNION ALL
-- Pedido #100000: o ÚNICO pedido da Maria Exclusão
SELECT 100000, 500, 'loja_a', 'pendente', now() - interval '3 days', 6, 1, NULL, NULL;

INSERT INTO public.pedidos_pro (id, loja_id, cliente_id, status, valor_total, criado_em)
SELECT s.id, s.loja_id, s.cliente_id, s.status,
       s.q1 * pr1.preco + COALESCE(s.q2 * pr2.preco, 0),
       s.criado_em
FROM _seed s
JOIN public.produtos pr1 ON pr1.id = s.p1
LEFT JOIN public.produtos pr2 ON pr2.id = s.p2
ORDER BY s.id;

INSERT INTO public.itens_pedido (pedido_id, produto_id, quantidade, preco_unitario)
SELECT pedido_id, produto_id, quantidade, preco
FROM (
  SELECT s.id AS pedido_id, 1 AS ordem, s.p1 AS produto_id, s.q1 AS quantidade, pr.preco
  FROM _seed s JOIN public.produtos pr ON pr.id = s.p1
  UNION ALL
  SELECT s.id, 2, s.p2, s.q2, pr.preco
  FROM _seed s JOIN public.produtos pr ON pr.id = s.p2
) x
ORDER BY pedido_id, ordem;

-- Espelho no tabelão: mesmos pedidos, mas com tudo repetido em texto.
INSERT INTO public.pedidos_vibe (id, loja_id, loja_nome, cliente_id, cliente_nome, cliente_email,
                                 itens_texto, categoria_principal, fornecedor_produto,
                                 status, valor_total, criado_em)
SELECT s.id, s.loja_id, l.nome, c.id, c.nome, c.email,
       pr1.nome || ' (' || s.q1 || 'x)' || COALESCE(', ' || pr2.nome || ' (' || s.q2 || 'x)', ''),
       pr1.categoria, pr1.fornecedor,
       s.status,
       s.q1 * pr1.preco + COALESCE(s.q2 * pr2.preco, 0),
       s.criado_em
FROM _seed s
JOIN public.lojas l      ON l.id = s.loja_id
JOIN public.clientes c   ON c.id = s.cliente_id
JOIN public.produtos pr1 ON pr1.id = s.p1
LEFT JOIN public.produtos pr2 ON pr2.id = s.p2
ORDER BY s.id;

DROP TABLE _seed;

-- 5) Sequences e estatísticas -------------------------------------------
SELECT setval(pg_get_serial_sequence('public.clientes',     'id'), (SELECT max(id) FROM public.clientes));
SELECT setval(pg_get_serial_sequence('public.produtos',     'id'), (SELECT max(id) FROM public.produtos));
SELECT setval(pg_get_serial_sequence('public.pedidos_pro',  'id'), (SELECT max(id) FROM public.pedidos_pro));
SELECT setval(pg_get_serial_sequence('public.pedidos_vibe', 'id'), (SELECT max(id) FROM public.pedidos_vibe));

ANALYZE public.lojas;
ANALYZE public.clientes;
ANALYZE public.produtos;
ANALYZE public.pedidos_pro;
ANALYZE public.itens_pedido;
ANALYZE public.pedidos_vibe;
ANALYZE public.faturamento_sem_rls;
ANALYZE public.faturamento_seguro;
ANALYZE public.perfis_inseguro;
ANALYZE public.perfis_seguro;

-- Conferência rápida
SELECT
  (SELECT count(*) FROM public.pedidos_pro)                       AS pedidos_pro,
  (SELECT count(*) FROM public.pedidos_vibe)                      AS pedidos_vibe,
  (SELECT count(*) FROM public.itens_pedido)                      AS itens,
  (SELECT count(*) FROM public.pedidos_pro WHERE cliente_id = 1)  AS pedidos_joao,
  (SELECT count(*) FROM public.pedidos_pro WHERE cliente_id = 500) AS pedidos_maria;
