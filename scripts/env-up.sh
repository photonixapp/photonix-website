#!/bin/sh
# Starts the dev stack in an agent platform env pod (.agent/project.yml env.up) and returns
# once the site answers. Safe to run again.
set -e
cd "$(dirname "$0")/.."
COMPOSE="docker compose -f docker-compose.yml -f docker-compose.agent.yml"

# The env pod never gets .git, but the image copies it and the site reads its modified time
mkdir -p .git
[ -e .git/HEAD ] || touch .git/HEAD

$COMPOSE up -d

tries=0
until curl -fs -o /dev/null http://localhost:8880/ && curl -fs -o /dev/null http://localhost:8001/docs/; do
  tries=$((tries + 1))
  if [ "$tries" -ge 60 ]; then
    echo "env-up: the site did not answer within 5 minutes"
    $COMPOSE logs --tail 50 website
    exit 1
  fi
  sleep 5
done
echo "env-up: ready"
