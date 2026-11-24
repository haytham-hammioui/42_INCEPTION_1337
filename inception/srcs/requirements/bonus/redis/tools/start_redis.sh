#!/bin/sh
set -eu

echo "Starting Redis..."

exec redis-server /etc/redis/redis.conf