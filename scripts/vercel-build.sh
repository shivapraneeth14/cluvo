#!/usr/bin/env bash
# Vercel build entrypoint (referenced by the Vercel project's Build Command:
#   bash scripts/vercel-build.sh
# so the full command stays under Vercel's 256-char limit and versioned in git).
#
# PERMANENT RULE (docs/ENV.md): environment values come ONLY from build-time
# injection. SUPABASE_* come from Vercel project env vars. Cloudinary uploads
# are signed by the Supabase Edge Function, so no Cloudinary variables are
# needed here (and the API secret must never be present in a browser build).
# No value is hardcoded here and none lives in source code.
set -euo pipefail

export PATH="/vercel/flutter/bin:$PATH"

flutter pub get
flutter build web --release \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  --dart-define=RAZORPAY_KEY_ID="$RAZORPAY_KEY_ID" \
  --dart-define=SHARE_BASE_URL="${SHARE_BASE_URL:-}"
