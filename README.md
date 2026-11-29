# Витрины интернет-магазина в Greenplum

как я поняла, здесь нужно было из сырых данных собрать в гринплам витрины для анализа продаж, покупателей и возвратов, и получается у нас исходные таблицы лежат в postgres, лоадер копирует их в гринплам, а сам стенд запускается через докер, в dbt я разделила обработку на staging, intermediate и marts, как мы делали на лекциях, то есть получили три этапа - подготовку отдельных таблиц, соединения и расчеты, и потом уже готовые витрины

в работе с платежами оказалось что важно сначала получить итог по каждому заказу, иначе из-за нескольких платежей сумма заказа начнет повторяться при соединении, еще дополнительно решила добавить витрину возвратов по брендам, где заказ учитывается для бренда один раз, даже если в нем несколько товаров этого бренда, ну для удобства в общем, как будто это именно на практике было бы нужно, ну и dbt у меня собирает модели по зависимостям и запускает тесты на ключики, связи и суммы

## Модель данных

```mermaid
erDiagram
    dim_customers ||--o{ fct_orders : customer_id
    dim_customers ||--o{ fct_order_items : customer_id
    dim_dates ||--o{ fct_orders : order_date
    dim_dates ||--o{ fct_order_items : order_date
    dim_products ||--o{ fct_order_items : product_id
    fct_orders ||--o{ fct_order_items : order_id
    dim_dates ||--o{ fct_brand_returns : order_date

    classDef default fill:#fff0f5,stroke:#b66a87,color:#432334
    classDef fact fill:#f8d7e5,stroke:#a85375,color:#432334
    class fct_orders,fct_order_items,fct_brand_returns fact
```

| Витрина | Зернистость | Для чего нужна |
| --- | --- | --- |
| `fct_orders` | Один заказ, тестовые исключены | Средний чек по городам, суммы оплат и возвратов |
| `fct_order_items` | Один товар в заказе, тестовые исключены | Выручка по категориям и месяцам |
| `dim_customers` | Один зарегистрированный клиент | Доля покупателей среди клиентов каждого канала привлечения |
| `dim_products` | Один товар | Группировка по бренду, категории, ее родителю или корню дерева |
| `dim_dates` | Один календарный день | Сравнение продаж по месяцам, кварталам и дням недели |
| `fct_brand_returns` | Один бренд за один день оформления заказов | Доля возвратов среди заказов с товарами бренда |

### Хранение в Greenplum

| Витрина | Распределение | Хранение | Почему |
| --- | --- | --- | --- |
| `fct_orders` | `DISTRIBUTED BY (order_id)` | Строковое `heap` | Номер заказа используется в соединениях с позициями и совпадает с ключом распределения `raw.orders`, `raw.order_items` и `raw.payments` |
| `fct_order_items` | `DISTRIBUTED BY (order_id)` | Колоночное `ao_column` | Одинаковый ключ у двух фактов позволяет соединять их по `order_id` на одном сегменте, при разных ключах нужна пересылка строк, а колоночное хранение позволяет читать только нужные поля |
| `dim_customers` | `DISTRIBUTED REPLICATED` | Строковое `heap` | Учебное измерение содержит 40 клиентов, его копия на каждом сегменте позволяет соединять факт по `customer_id` без пересылки справочника |
| `dim_products` | `DISTRIBUTED REPLICATED` | Строковое `heap` | Справочник из 13 товаров можно целиком хранить на каждом сегменте и локально присоединять к позициям по `product_id` |
| `dim_dates` | `DISTRIBUTED REPLICATED` | Строковое `heap` | Каждый сегмент может присоединить небольшой календарь по `order_date` |
| `fct_brand_returns` | `DISTRIBUTED BY (brand_date_id)` | Строковое `heap` | Ключ из даты и бренда распределяет строки по сегментам даже при небольшом числе брендов |

### Граф зависимостей dbt

![Граф зависимостей от исходных таблиц до витрин](docs/lineage.png)

## Spark и MinIO

Spark читает ту же базу `shop`, что и загрузчик Greenplum. Запусти стенд практики 7 с бакетом `de-course`. Размести этот репозиторий в папке `study/store_hse` стенда, чтобы в контейнере он был доступен по пути `/home/student/study/store_hse`.

Из корня репозитория запусти PostgreSQL и добавь события. Скрипт можно повторить на уже созданной базе.

```bash
docker compose up -d --wait postgres
docker compose exec -T postgres psql -U student -d shop -v ON_ERROR_STOP=1 < init/postgres/02_events.sql
```

Один раз подключи контейнер PostgreSQL к сети практики. Последняя команда запускает загрузку и проверки за две даты. Spark использует UTC, чтобы время и даты партиций совпадали с исходными значениями в PostgreSQL.

```bash
docker network connect --alias shop-postgres de-practice-7_default "$(docker compose ps -q postgres)"
docker exec -e POSTGRES_HOST=shop-postgres ubuntu-vm \
    bash /home/student/study/store_hse/spark_check/runner.sh
```

Перед остановкой стенда практики через `docker compose down` отключи от его сети общий PostgreSQL. Выполни из корня репозитория `docker network disconnect de-practice-7_default "$(docker compose ps -q postgres)"`.
