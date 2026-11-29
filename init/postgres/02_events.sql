BEGIN;

CREATE TABLE IF NOT EXISTS public.events (
    event_id integer PRIMARY KEY,
    customer_id integer REFERENCES public.customers(customer_id),
    event_time timestamp NOT NULL,
    event_type text NOT NULL,
    product_id integer REFERENCES public.products(product_id),
    session_id text
);

INSERT INTO public.events (event_id, customer_id, event_time, event_type, product_id, session_id) VALUES
    (201, 1, '2026-03-01 09:55', 'product_view', 1, 's-1'),
    (202, 1, '2026-03-01 09:56', 'add_to_cart', 1, 's-1'),
    (203, 1, '2026-03-01 09:58', 'checkout', 1, 's-1'),
    (204, 1, '2026-03-01 10:05', 'purchase', 1, 's-1'),
    (205, 2, '2026-03-01 10:50', 'product_view', 2, 's-2'),
    (206, 2, '2026-03-01 10:52', 'add_to_cart', 2, 's-2'),
    (207, 2, '2026-03-01 11:00', 'checkout', 2, 's-2'),
    (208, 2, '2026-03-01 11:05', 'purchase', 2, 's-2'),
    (209, 3, '2026-03-03 12:45', 'product_view', 4, 's-3'),
    (210, 3, '2026-03-03 12:47', 'add_to_cart', 4, 's-3'),
    (211, 3, '2026-03-03 12:50', 'checkout', 4, 's-3'),
    (212, 3, '2026-03-03 13:05', 'purchase', 4, 's-3'),
    (213, 4, '2026-03-04 14:55', 'product_view', 5, 's-4'),
    (214, 4, '2026-03-04 15:00', 'add_to_cart', 5, 's-4'),
    (215, 5, '2026-03-05 16:50', 'product_view', 7, 's-5'),
    (216, 5, '2026-03-05 17:05', 'purchase', 7, 's-5'),
    (217, 6, '2026-03-06 17:55', 'product_view', 5, 's-6'),
    (218, 6, '2026-03-06 18:07', 'purchase', 5, 's-6'),
    (219, 7, '2026-03-08 19:55', 'product_view', 8, 's-7'),
    (220, 7, '2026-03-08 20:05', 'purchase', 8, 's-7'),
    (221, NULL, '2026-03-08 21:00', 'product_view', 1, NULL),
    (222, NULL, '2026-03-08 21:01', 'product_view', 3, NULL),
    (223, 8, '2026-03-10 10:55', 'product_view', 3, 's-8'),
    (224, 8, '2026-03-10 11:06', 'purchase', 3, 's-8')
ON CONFLICT (event_id) DO NOTHING;

INSERT INTO public.events (event_id, customer_id, event_time, event_type, product_id, session_id)
SELECT o.order_id * 10 + s.n,
       o.customer_id,
       o.order_created_at + s.m * interval '1 minute',
       CASE WHEN s.n = 1 THEN 'product_view'
            WHEN s.n = 2 THEN 'add_to_cart'
            WHEN o.status IN ('paid', 'returned', 'test') THEN 'purchase'
            ELSE 'checkout' END,
       i.product_id,
       's-extra-' || o.order_id
FROM public.orders AS o
JOIN (
    SELECT order_id, min(product_id) AS product_id
    FROM public.order_items
    WHERE order_id BETWEEN 121 AND 240
    GROUP BY order_id
) AS i USING (order_id)
CROSS JOIN (VALUES (1, -20), (2, -10), (3, 5)) AS s(n, m)
WHERE o.order_id BETWEEN 121 AND 240
ON CONFLICT (event_id) DO NOTHING;

INSERT INTO public.events (event_id, customer_id, event_time, event_type, product_id, session_id) VALUES
    (2411, 1, '2026-07-11 09:40', 'product_view', 10, 's-extra-241'),
    (2412, 1, '2026-07-11 09:50', 'add_to_cart', 10, 's-extra-241'),
    (2413, 1, '2026-07-11 10:05', 'purchase', 10, 's-extra-241')
ON CONFLICT (event_id) DO NOTHING;

COMMIT;
