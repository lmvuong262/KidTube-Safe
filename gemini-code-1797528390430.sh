python3 scripts/qa_gate.py
git init
git add .
git commit -m "Release Mora v17.8: Full codebase audit, localized Zodiac/Element & market-sorted schedule"
git branch -M main
git remote remove origin 2>/dev/null || true
git remote add origin https://github.com/lmvuong262/Mora-iOS.git
git push -u origin main --force