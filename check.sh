#!/usr/bin/env bash
# Is the target answering at all? Any HTTP answer below 500 counts (the target may refuse this runner with 403 -
# that still proves the machine, its network and its front door are alive). Three tries, a minute apart; only when
# all three fail is it "down". One message when it goes down, one when it is back. Nothing is printed about the target.
set -u
mkdir -p state
# A manual test run: another address, its own state file, every message marked as a test.
file=state/down; mark=""
if [ -n "${TEST_URL:-}" ]; then TARGET_URL="$TEST_URL"; file=state/test-down; mark="🔧 בדיקה בלבד, אין תקלה: "; fi
was=$(cat "$file" 2>/dev/null || echo no)
ok=no
for i in 1 2 3; do
  code=$(curl -s -o /dev/null -m 20 -w '%{http_code}' "$TARGET_URL" || true)
  if [ "${code:-000}" -ge 100 ] 2>/dev/null && [ "$code" -lt 500 ]; then ok=yes; break; fi
  echo "try $i: no good answer (${code:-000})"
  [ "$i" -lt 3 ] && sleep 60
done
say() {
  body=$(jq -cn --arg to "$NOTIFY_TO" --arg text "$mark$1" '{event: "system_alert", to: $to, text: $text}')
  curl -s -o /dev/null -m 20 -X POST "$NOTIFY_URL" -H 'content-type: application/json' -H "x-bp-key: $NOTIFY_KEY" -d "$body" \
    && echo "message sent" || echo "message NOT sent"
}
now=$(TZ=Asia/Jerusalem date +%H:%M)
if [ "$ok" = yes ]; then
  echo "answering"
  if [ "$was" = yes ]; then say "✅ חזר: השרת של המערכת עונה שוב מבחוץ ($now). נבדק מ-GitHub."; fi
  echo no > "$file"
  echo "down=no" >> "$GITHUB_OUTPUT"
else
  echo "DOWN"
  if [ "$was" != yes ]; then say "🚨 השרת של המערכת לא עונה מבחוץ בכלל ($now, שלוש בדיקות). נבדק מ-GitHub, מחוץ לחברת האחסון."; fi
  echo yes > "$file"
  echo "down=yes" >> "$GITHUB_OUTPUT"
fi
