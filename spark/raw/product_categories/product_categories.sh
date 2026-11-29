#!/usr/bin/env bash
set -e

cd "$(dirname "${BASH_SOURCE[0]}")"
export TZ=UTC
exec spark-submit \
    --master spark://spark-master:7077 \
    --name "load-product-categories" \
    --deploy-mode client \
    --conf spark.executor.instances=1 \
    --conf spark.executor.cores=1 \
    --conf spark.executor.memory=1g \
    --conf spark.driver.memory=1g \
    --conf spark.executorEnv.TZ=UTC \
    --conf spark.dynamicAllocation.enabled=false \
    "product_categories.py" "$@"
