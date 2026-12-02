#!/bin/bash
# BeeShell'ni GitHub'ga yuklab, Windows exe'lar avtomatik yig'ilishini boshlaydi.
# MacBook'da ikki marta bosib ishga tushiring (gh CLI o'rnatilgan va login bo'lgan bo'lsin).
set -e
cd "$(dirname "$0")/.."
echo "BeeShell -> GitHub ..."
git init -b main 2>/dev/null || true
git add -A
git commit -m "BeeShell Flutter" 2>/dev/null || git commit -m "BeeShell update" 2>/dev/null || true
if ! git remote get-url origin >/dev/null 2>&1; then
  gh repo create ozodmeofficial/beeshell --private --source=. --remote=origin --push
else
  git push -u origin main
fi
echo ""
echo "Tayyor! Yig'ilishni shu yerda kuzating:"
echo "  https://github.com/ozodmeofficial/beeshell/actions"
echo "Yig'ilgach, Artifacts ichidan BeeShell-Setup.zip ni yuklab oling."
