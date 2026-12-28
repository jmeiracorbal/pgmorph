#!/usr/bin/env bash
set -Eeo pipefail

alembic -c /opt/pgmorph/alembic.ini upgrade head
