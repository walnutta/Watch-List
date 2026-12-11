#!/bin/sh
set -eu
bundle exec ruby bin/rails db:prepare
exec bundle exec puma -b tcp://0.0.0.0:3000
